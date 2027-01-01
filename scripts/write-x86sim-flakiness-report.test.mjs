import assert from 'node:assert/strict'
import {describe, it} from 'node:test'

import {ReportUtils} from '@flakiness/sdk'

import {buildX86simReport} from './write-x86sim-flakiness-report.mjs'

/** An activity as x86sim's results.json lists it, times in seconds. */
function activity(title, start, finish, children = [], uuid = title) {
	return {uuid, title, type: 'com.apple.dt.xctest.activity-type.internal', start, finish, children}
}

function test(name, result, rest = {}) {
	return {
		class: 'AllAboutAnythingUITests.ModuleNewsTests',
		name,
		identifier: `ModuleNewsTests/${name}`,
		result,
		duration: 1.5,
		failures: [],
		started: 1000,
		activities: [activity('Set Up', 1000.25, 1000.5), activity('Tap', 1000.5, 1001)],
		...rest,
	}
}

function results(...tests) {
	return {
		runtime: 'ios-27.2-24B8117-arm64',
		started_unix: 900,
		targets: [{name: 'AllAboutAnythingUITests', kind: 'ui', tests}],
	}
}

function build(json, options = {}) {
	return buildX86simReport(json, {
		shard: '2',
		commitId: 'a'.repeat(40),
		x86simVersion: '0.21.0',
		...options,
	})
}

const FAILED = test('testFails', 'failed', {
	failures: [{file: '/build/source/uitests/ModuleNewsTests.swift', line: 21, message: 'not equal'}],
	attachments: [
		{name: 'Failure', path: '/out/failure.png', type: 'public.png', time: 1000.9, activity: 'Tap'},
	],
})

describe('buildX86simReport', () => {
	it('reports under an environment of its own, apart from the Macs', () => {
		const {environments, testRunner, category} = build(results(test('testOne', 'passed')))
		assert.deepEqual(environments, [
			{name: 'x86sim', systemData: {osName: 'iOS', osVersion: '27.2'}},
		])
		assert.deepEqual(testRunner, {name: 'x86sim', version: '0.21.0'})
		assert.equal(category, 'xcuitest')
	})

	it('names a test as the Macs do, and times it from its first activity', () => {
		const [suite] = build(results(test('testOne', 'passed'))).suites
		assert.equal(suite.title, 'ModuleNewsTests')
		assert.equal(suite.tests[0].title, 'testOne()')
		const [attempt] = suite.tests[0].attempts
		assert.equal(attempt.status, 'passed')
		assert.equal(attempt.startTimestamp, 1000250)
		assert.equal(attempt.duration, 1500)
		assert.deepEqual(
			attempt.steps.map((step) => step.title),
			['Set Up', 'Tap'],
		)
	})

	it('gives a failure its line in the repository and its screenshot', () => {
		const report = build(results(FAILED), {screenshotIds: new Map([['/out/failure.png', 'abc']])})
		const [attempt] = report.suites[0].tests[0].attempts
		assert.equal(attempt.status, 'failed')
		assert.deepEqual(attempt.errors, [
			{
				message: 'not equal',
				location: {file: 'uitests/ModuleNewsTests.swift', line: 21, column: 1},
			},
		])
		assert.deepEqual(attempt.steps[1].attachments, [
			{name: 'Failure', contentType: 'image/png', id: 'abc'},
		])
	})

	it('gives a retried test an attempt for each time it ran', () => {
		const failure = {
			file: '/build/source/uitests/ModuleNewsTests.swift',
			line: 21,
			message: 'not yet',
		}
		const flaky = test('testFlaky', 'passed', {
			failures: [failure],
			iterations: [
				{iteration: 1, result: 'failed', duration: 2, failures: [failure], started: 1000},
				{iteration: 2, result: 'passed', duration: 1, failures: [], started: 1002},
			],
			activities: [
				activity('Set Up', 1000.25, 1000.5, [], 'first'),
				activity('Set Up', 1002.25, 1002.5, [], 'second'),
			],
			attachments: [
				{name: 'Failure', path: '/out/a.png', type: 'public.png', time: 1000.4, activity: 'first'},
			],
		})
		const report = build(results(flaky), {screenshotIds: new Map([['/out/a.png', 'abc']])})
		const {attempts} = report.suites[0].tests[0]
		assert.deepEqual(
			attempts.map(({status, startTimestamp, duration}) => [status, startTimestamp, duration]),
			[
				['failed', 1000250, 2000],
				['passed', 1002250, 1000],
			],
		)
		assert.deepEqual(
			attempts.map(({errors = []}) => errors.map(({message}) => message)),
			[['not yet'], []],
		)
		assert.equal(attempts[0].steps[0].attachments[0].id, 'abc')
		assert.equal(attempts[1].steps.length, 1)
	})

	it('reports a skipped test and an expected failure as expected', () => {
		const [suite] = build(
			results(
				test('testSkips', 'skipped', {skip_message: 'not today'}),
				test('testKnown', 'expected_failure', {
					expected_failures: [{message: 'no fixture', reason: 'no story'}],
				}),
			),
		).suites
		const [skipped, known] = suite.tests.map(({attempts}) => attempts[0])
		assert.equal(skipped.status, skipped.expectedStatus)
		assert.deepEqual(skipped.annotations, [{type: 'skip', description: 'not today'}])
		assert.equal(known.status, 'failed')
		assert.equal(known.expectedStatus, 'failed')
		assert.deepEqual(known.annotations, [{type: 'fail', description: 'no story'}])
	})

	it('counts a result it does not know as a failure', () => {
		const [suite] = build(results(test('testOdd', 'exploded'))).suites
		assert.equal(suite.tests[0].attempts[0].status, 'failed')
	})

	it('has nothing to report for a run that ended before any test', () => {
		assert.equal(build(results()), null)
	})

	it('is a report flakiness.io accepts', () => {
		assert.equal(
			ReportUtils.validateReport(build(results(FAILED, test('testOne', 'passed')))),
			undefined,
		)
	})
})
