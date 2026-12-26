import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import {after, before, describe, it} from 'node:test'

import {dataEditorTestsNeeded} from './data-editor-tests-needed.mjs'
import {REPO_ROOT} from './paths.mjs'
import {uitestsNeeded} from './uitests-needed.mjs'

/** The command a workflow lists a change's files with, taken from its Decide step. */
function listCommand(workflow) {
	let text = fs.readFileSync(path.join(REPO_ROOT, '.github/workflows', workflow), 'utf8')
	let command = text.match(/if (git .*"\$RANGE") > changed\.txt; then/u)?.[1]
	assert.ok(command, `${workflow} lists no changed files`)
	return command
}

// The gates read paths as git prints them, so these run the workflows' own
// commands on a real repository.
describe('the files a workflow gives its gate', () => {
	let repo

	let git = (...args) => execFileSync('git', args, {cwd: repo, encoding: 'utf8', stdio: 'pipe'})

	/** Commits `change`, and gives the files `workflow` lists for it. */
	function filesListed(workflow, change) {
		let from = git('rev-parse', 'HEAD').trim()
		change()
		git('add', '--all')
		git('commit', '--quiet', '--message', 'change')
		return execFileSync('bash', ['-c', listCommand(workflow)], {
			cwd: repo,
			encoding: 'utf8',
			env: {...process.env, RANGE: `${from}..HEAD`},
		})
			.split('\n')
			.filter(Boolean)
	}

	function write(file, text) {
		fs.mkdirSync(path.dirname(path.join(repo, file)), {recursive: true})
		fs.writeFileSync(path.join(repo, file), text)
	}

	before(() => {
		repo = fs.mkdtempSync(path.join(os.tmpdir(), 'macos-test-gates-'))
		git('init', '--quiet')
		git('config', 'user.name', 'Test')
		git('config', 'user.email', 'test@example.com')
		git('config', 'commit.gpgsign', 'false')
		write('macos/DataEditor/AppModel.swift', 'struct AppModel {}\n')
		write('source/lib/colors.ts', 'export const gold = "#8B7512"\n')
		git('add', '--all')
		git('commit', '--quiet', '--message', 'start')
	})

	after(() => fs.rmSync(repo, {recursive: true, force: true}))

	it('names a file whose name is not ASCII as it is', () => {
		let library = 'data/building-hours/4-3-rølvaag-library.yaml'

		let files = filesListed('data-editor.yml', () => write(library, 'name: one\n'))
		assert.equal(dataEditorTestsNeeded(files, {push: true}), true)

		files = filesListed('ios.yml', () => write(library, 'name: two\n'))
		assert.equal(uitestsNeeded(files), false)
	})

	it('names where a moved file came from', () => {
		let move = (from, to) => () => {
			fs.mkdirSync(path.dirname(path.join(repo, to)), {recursive: true})
			fs.renameSync(path.join(repo, from), path.join(repo, to))
		}

		let files = filesListed(
			'data-editor.yml',
			move('macos/DataEditor/AppModel.swift', 'docs/AppModel.swift'),
		)
		assert.equal(dataEditorTestsNeeded(files, {push: true}), true)

		files = filesListed('ios.yml', move('source/lib/colors.ts', 'source/lib/__tests__/colors.ts'))
		assert.equal(uitestsNeeded(files), true)
	})
})
