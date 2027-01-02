import assert from 'node:assert/strict'
import {mkdirSync, mkdtempSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {describe, it} from 'node:test'

import {buildBlock, measureApp, readEstimate} from './app-size-estimate.mjs'

const KiB = 1024
const SHA = 'a'.repeat(40)
const BASE = 'b'.repeat(40)

let estimate = (byGroup, sha = SHA) => ({version: 1, sha, byGroup})

describe('measureApp', () => {
	it('sums native code and resources by group, without the JS bundle and its images', () => {
		let app = join(mkdtempSync(join(tmpdir(), 'estimate-')), 'Olaf.app')
		mkdirSync(join(app, 'Frameworks/React.framework'), {recursive: true})
		mkdirSync(join(app, 'assets/images'), {recursive: true})
		for (let [path, bytes] of [
			['Olaf', 50],
			['Assets.car', 20],
			['Info.plist', 3],
			['Frameworks/React.framework/React', 40],
			['main.jsbundle', 1000],
			['main.jsbundle.map', 1000],
			['assets/images/a.png', 1000],
		]) {
			writeFileSync(join(app, path), 'x'.repeat(bytes))
		}
		assert.deepEqual(measureApp(app, SHA), {
			version: 1,
			sha: SHA,
			byGroup: {Olaf: 50, 'Assets.car': 20, '(other)': 3, 'Frameworks/React.framework': 40},
		})
	})

	it('throws when the app has no main binary', () => {
		let app = join(mkdtempSync(join(tmpdir(), 'estimate-')), 'Olaf.app')
		mkdirSync(app)
		writeFileSync(join(app, 'Info.plist'), 'x')
		assert.throws(() => measureApp(app, SHA), /no main binary/u)
	})
})

describe('readEstimate', () => {
	let path = join(mkdtempSync(join(tmpdir(), 'estimate-')), 'estimate.json')
	let read = (value) => {
		writeFileSync(path, typeof value === 'string' ? value : JSON.stringify(value))
		return readEstimate(path)
	}

	it('reads an estimate', () => {
		assert.deepEqual(read(estimate({a: 1})), estimate({a: 1}))
	})

	it('reads anything else as none', () => {
		assert.equal(readEstimate(join(tmpdir(), 'absent-estimate.json')), null)
		assert.equal(read('<html>'), null)
		assert.equal(read('null'), null)
		assert.equal(read({...estimate({a: 1}), version: 0}), null)
		assert.equal(read(estimate({a: 'x'})), null)
		assert.equal(read(estimate(['a'])), null)
		assert.equal(read(estimate({a: 1}, 'not a sha')), null)
	})
})

describe('buildBlock', () => {
	let build = (before, after, options = {}) =>
		buildBlock({
			head: estimate(after),
			baseline: before && estimate(before, BASE),
			baseSha: BASE,
			...options,
		})

	it('shows the change and the groups that moved', () => {
		let block = build({Olaf: 100 * KiB, same: 5}, {Olaf: 112 * KiB, same: 5, new: KiB})
		assert.match(block, /^<!-- aao-app-size-estimate -->\n### App size estimate\n/u)
		assert.match(block, /^\*\*\+13\.0 KiB\*\* of native code and resources at `aaaaaaa`\.$/mu)
		assert.match(block, /^\| Olaf \| 100\.0 KiB \| 112\.0 KiB \| \+12\.0 KiB \|$/mu)
		assert.match(block, /^\| new \| — \| 1\.0 KiB \| \+1\.0 KiB \|$/mu)
		assert.doesNotMatch(block, /same/u)
		assert.match(block, /Debug/u)
		assert.match(block, /<!-- \/aao-app-size-estimate -->$/u)
	})

	it('says so when nothing moved', () => {
		let block = build({Olaf: 100}, {Olaf: 100})
		assert.match(block, /^No change to native code and resources at `aaaaaaa`\.$/mu)
		assert.doesNotMatch(block, /\| Before \|/u)
	})

	it('shows groups that moved even when they cancel out', () => {
		let block = build({a: 100, b: 200}, {a: 200, b: 100})
		assert.match(block, /^\*\*0 B\*\* of native/mu)
		assert.match(block, /^\| a \| 100 B \| 200 B \| \+100 B \|$/mu)
	})

	it('warns about growth over the limit, and not at it', () => {
		let limit = 500 * KiB
		assert.doesNotMatch(build({a: 0}, {a: limit}), /WARNING/u)
		assert.match(
			build({a: 0}, {a: limit + 1}),
			/^> \[!WARNING\]\n> That is over 500\.0 KiB\. It fails nothing/mu,
		)
	})

	it("does not warn when the growth may be someone else's", () => {
		let block = build({a: 0}, {a: 501 * KiB}, {baseSha: 'c'.repeat(40)})
		assert.match(block, /\+501\.0 KiB/u)
		assert.doesNotMatch(block, /WARNING/u)
	})

	it('names an older master commit it compared with', () => {
		let block = build({a: 1}, {a: 2}, {baseSha: 'c'.repeat(40)})
		assert.match(block, /Compared with master at `bbbbbbb`, older than this PR's base `ccccccc`/u)
	})

	it('says when there is nothing to compare with', () => {
		let block = build(null, {a: 1})
		assert.match(block, /^No estimate for master to compare `aaaaaaa` with\.$/mu)
	})

	it('drops a group whose name is unsafe to print', () => {
		let block = build({}, {'x | @someone': 5, 'Frameworks/A.framework': 5})
		assert.doesNotMatch(block, /someone/u)
		assert.match(block, /Frameworks\/A\.framework/u)
	})
})
