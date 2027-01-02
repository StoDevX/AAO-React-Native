import assert from 'node:assert/strict'
import {execFileSync} from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import {describe, it} from 'node:test'
import {parse} from 'yaml'

import {combineVerdicts, shardVerdict} from './linux-uitest-verdict.mjs'
import {REPO_ROOT} from './paths.mjs'

const test = (name, result) => ({class: 'AllAboutAnythingUITests.HoursTests', name, result})
const results = (...tests) => ({targets: [{tests}]})

describe('shardVerdict', () => {
	it('passes when the run succeeded', () => {
		assert.equal(shardVerdict('success', results(test('testOne', 'passed'))), 'passed')
	})

	it('fails when a test failed', () => {
		assert.equal(
			shardVerdict('failure', results(test('testOne', 'passed'), test('testTwo', 'failed'))),
			'failed',
		)
	})

	it('has none when the run failed but no test did', () => {
		assert.equal(shardVerdict('failure', results(test('testOne', 'passed'))), 'none')
	})

	it('has none when the tests never ran', () => {
		assert.equal(shardVerdict('skipped', null), 'none')
		assert.equal(shardVerdict('failure', null), 'none')
	})

	it('has none when a run that says it succeeded left no results', () => {
		assert.equal(shardVerdict('success', null), 'none')
		assert.equal(shardVerdict('success', results()), 'none')
	})

	it('does not count a failure that a retry put right', () => {
		const retried = {
			...test('testOne', 'passed'),
			iterations: [{result: 'failed'}, {result: 'passed'}],
		}
		assert.equal(shardVerdict('success', results(retried)), 'passed')
	})
})

describe('combineVerdicts', () => {
	it('passes only when every shard did', () => {
		assert.equal(combineVerdicts(['passed', 'passed'], 2), 'passed')
		assert.equal(combineVerdicts(['passed', 'none'], 2), 'none')
	})

	it('has none when a shard is missing', () => {
		assert.equal(combineVerdicts(['passed'], 2), 'none')
		assert.equal(combineVerdicts([], 0), 'none')
	})

	it('fails when any shard did, whatever became of the rest', () => {
		assert.equal(combineVerdicts(['failed', 'none'], 3), 'failed')
	})
})

// Runs the step as ios.yml has it, on what GitHub would give it.
describe('UITest Conclusion', () => {
	const MACS = [
		'uitest-gate',
		'uitest-plan',
		'ios-build',
		'ios-bundle',
		'ios-cache-check',
		'ios-uitest',
	]

	function conclude({linux = 'success', verdict = '', ...others}) {
		const text = fs.readFileSync(path.join(REPO_ROOT, '.github/workflows/ios.yml'), 'utf8')
		const step = parse(text).jobs['uitest-conclusion'].steps.find(({id}) => id === 'conclude')
		const needs = Object.fromEntries(
			MACS.map((job) => [job, {result: others[job] ?? 'success', outputs: {}}]),
		)
		needs.linux = {result: linux, outputs: verdict ? {verdict} : {}}
		// No newer run took over.
		const bin = fs.mkdtempSync(path.join(os.tmpdir(), 'uitest-conclusion-'))
		fs.writeFileSync(path.join(bin, 'gh'), '#!/bin/sh\necho 0\n', {mode: 0o755})
		try {
			execFileSync('bash', ['-e', '-c', step.run], {
				stdio: 'pipe',
				env: {...process.env, PATH: `${bin}:${process.env.PATH}`, RESULTS: JSON.stringify(needs)},
			})
			return 'green'
		} catch {
			return 'red'
		} finally {
			fs.rmSync(bin, {recursive: true})
		}
	}

	const macsSkipped = {'uitest-plan': 'skipped', 'ios-build': 'skipped', 'ios-uitest': 'skipped'}

	it('is green when Linux passed and the Macs were not needed', () => {
		assert.equal(conclude({verdict: 'passed', ...macsSkipped}), 'green')
	})

	it('is red when a test failed on Linux', () => {
		assert.equal(conclude({linux: 'failure', verdict: 'failed', ...macsSkipped}), 'red')
	})

	it("is the Macs' when Linux had no verdict", () => {
		assert.equal(conclude({linux: 'failure', verdict: 'none'}), 'green')
		assert.equal(conclude({linux: 'failure', verdict: 'none', 'ios-uitest': 'failure'}), 'red')
		assert.equal(conclude({linux: 'cancelled', 'ios-build': 'skipped'}), 'green')
	})

	it("is the Macs' where Linux does not run", () => {
		assert.equal(conclude({linux: 'skipped'}), 'green')
		assert.equal(conclude({linux: 'skipped', 'ios-build': 'abandoned'}), 'red')
	})

	it('is green when no test was needed', () => {
		assert.equal(conclude(macsSkipped), 'green')
	})

	it('is red when the run was cancelled while Linux was at work', () => {
		assert.equal(conclude({linux: 'cancelled', ...macsSkipped}), 'red')
	})
})
