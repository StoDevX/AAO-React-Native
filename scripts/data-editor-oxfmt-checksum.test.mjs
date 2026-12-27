import assert from 'node:assert/strict'
import {readFile} from 'node:fs/promises'
import path from 'node:path'
import {describe, it} from 'node:test'
import {REPO_ROOT} from './paths.mjs'

describe("the data editor's oxfmt checksum", () => {
	// embed-runtime.sh downloads the version in package.json and refuses an
	// archive this checksum does not match, but only a Mac job runs it
	it('is for the version in package.json', async () => {
		let {devDependencies} = JSON.parse(await readFile(path.join(REPO_ROOT, 'package.json'), 'utf8'))
		let checksum = await readFile(path.join(REPO_ROOT, 'macos/DataEditor/oxfmt.sha256'), 'utf8')
		assert.match(checksum, /^[0-9a-f]{64} {2}oxfmt_v\S+\n$/u)
		assert.equal(checksum.trim().split(/\s+/u)[1], `oxfmt_v${devDependencies.oxfmt}`)
	})
})
