import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import {after, before, describe, it} from 'node:test'
import {parse} from 'yaml'

import {REPO_ROOT} from './paths.mjs'

/** The step that decides whether a workflow's macOS tests run. */
function gateStep(workflow, job) {
	let text = fs.readFileSync(path.join(REPO_ROOT, '.github/workflows', workflow), 'utf8')
	return parse(text).jobs[job].steps.find((step) => step.id === 'gate')
}

// The scripts' own tests give them clean paths. These run the workflows' steps
// as written on a real repository, so they also cover the command that lists
// the changed files and the flags a step passes.
describe('the gates on macOS tests', () => {
	let repo

	let git = (...args) => execFileSync('git', args, {cwd: repo, encoding: 'utf8', stdio: 'pipe'})

	/** Commits `change`, and gives the files each gate lists and what it decides. */
	function decide(change, {push}) {
		let from = git('rev-parse', 'HEAD').trim()
		change()
		git('add', '--all')
		git('commit', '--quiet', '--message', 'change')
		return {
			editor: run(gateStep('data-editor.yml', 'gate'), from, push),
			uitests: run(gateStep('ios.yml', 'uitest-gate'), from, push),
		}
	}

	function run(step, from, push) {
		// What GitHub would work out for the variables the step declares.
		let values = {RANGE: `${from}..HEAD`, PUSH: push ? '--push' : ''}
		let declared = Object.keys(step.env).map((name) => [name, values[name]])
		let output = path.join(repo, '.git/output')
		fs.writeFileSync(output, '')
		execFileSync('bash', ['-e', '-c', step.run], {
			cwd: repo,
			stdio: 'pipe',
			env: {...process.env, ...Object.fromEntries(declared), GITHUB_OUTPUT: output},
		})
		return {
			files: fs.readFileSync(path.join(repo, 'changed.txt'), 'utf8').split('\n').filter(Boolean),
			output: fs.readFileSync(output, 'utf8').trim(),
		}
	}

	let write = (file, text) => () => {
		fs.mkdirSync(path.dirname(path.join(repo, file)), {recursive: true})
		fs.writeFileSync(path.join(repo, file), text)
	}

	let move = (from, to) => () => {
		fs.mkdirSync(path.dirname(path.join(repo, to)), {recursive: true})
		fs.renameSync(path.join(repo, from), path.join(repo, to))
	}

	before(() => {
		repo = fs.mkdtempSync(path.join(os.tmpdir(), 'macos-test-gates-'))
		git('init', '--quiet')
		git('config', 'user.name', 'Test')
		git('config', 'user.email', 'test@example.com')
		git('config', 'commit.gpgsign', 'false')
		// The steps run the scripts from the checkout's root.
		fs.symlinkSync(path.join(REPO_ROOT, 'scripts'), path.join(repo, 'scripts'))
		write('.git/info/exclude', '/scripts\n/changed.txt\n')()
		write('macos/DataEditor/AppModel.swift', 'struct AppModel {}\n')()
		write('source/lib/colors.ts', 'export const gold = "#8B7512"\n')()
		git('add', '--all')
		git('commit', '--quiet', '--message', 'start')
	})

	after(() => fs.rmSync(repo, {recursive: true, force: true}))

	it('read a file name that is not ASCII, and test data on a push alone', () => {
		let library = 'data/building-hours/4-3-rølvaag-library.yaml'

		let push = decide(write(library, 'name: one\n'), {push: true})
		assert.deepEqual(push.editor, {files: [library], output: 'needed=true'})
		assert.deepEqual(push.uitests, {files: [library], output: 'needed=false'})

		let pullRequest = decide(write(library, 'name: two\n'), {push: false})
		assert.deepEqual(pullRequest.editor, {files: [library], output: 'needed=false'})
	})

	it('see where a moved file came from', () => {
		let [model, moved] = ['macos/DataEditor/AppModel.swift', 'docs/AppModel.swift']
		let {editor} = decide(move(model, moved), {push: true})
		assert.deepEqual(editor, {files: [moved, model], output: 'needed=true'})

		let [colors, mock] = ['source/lib/colors.ts', 'source/lib/__tests__/colors.ts']
		let {uitests} = decide(move(colors, mock), {push: true})
		assert.deepEqual(uitests, {files: [mock, colors], output: 'needed=true'})
	})

	it('compare the versions in mise.toml, rather than count any change to it', () => {
		let tools = (versions) =>
			write('mise.toml', `[tools]\n${versions.map((line) => `${line}\n`).join('')}`)
		tools(['node = "24.0.0"', 'hk = "1.0.0"'])()
		git('add', '--all')
		git('commit', '--quiet', '--message', 'tools')

		for (let push of [true, false]) {
			let bump = push ? '2.0.0' : '3.0.0'
			let hk = decide(tools(['node = "24.0.0"', `hk = "${bump}"`]), {push})
			assert.deepEqual(hk.uitests, {files: ['mise.toml'], output: 'needed=false'})
			assert.deepEqual(hk.editor, {files: ['mise.toml'], output: 'needed=false'})
		}

		let node = decide(tools(['node = "25.0.0"', 'hk = "3.0.0"']), {push: true})
		assert.equal(node.uitests.output, 'needed=true')
		assert.equal(node.editor.output, 'needed=true')
	})
})
