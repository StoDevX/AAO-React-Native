#!/usr/bin/env node
/**
 * Write a Linux shard's UI-test results as a Flakiness report, for the
 * flakiness CLI to upload.
 *
 * x86sim's `results.json` holds what the Macs' result bundle does, so this
 * puts it in the bundle's shape and leaves the rest to
 * `write-uitest-flakiness-report.mjs`. The environment has a name of its own,
 * by which flakiness.io keeps these results apart from the Macs'.
 *
 * The UI-test job installs no packages, so this imports nothing beyond Node
 * and the scripts beside it.
 */

import {createHash} from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'

import {
	buildReport,
	readTestTags,
	runUrl,
	writeReport,
	X86SIM_ENVIRONMENT_NAME,
} from './write-uitest-flakiness-report.mjs'

/** Where Nix's sandbox has the checkout, which failures name their files in. */
const BUILD_ROOT = '/build/source'

const RESULTS = {
	passed: 'Passed',
	failed: 'Failed',
	skipped: 'Skipped',
	expected_failure: 'Expected Failure',
}

const IMAGE_TYPES = {
	'public.png': 'image/png',
	'public.jpeg': 'image/jpeg',
	'public.heic': 'image/heic',
}

/** The screenshots kept for a test, which are a failed one's. */
function screenshotsOf(test) {
	return (test.attachments ?? []).filter(({path: file, type}) => file && IMAGE_TYPES[type])
}

/** The bundle's nodes for what a test said as it failed or skipped. */
function toChildren(test) {
	const failures = (test.failures ?? []).map(({message, file, line}) => ({
		nodeType: 'Failure Message',
		name: message,
		sourceLocation: {filePath: file, lineNumber: line},
	}))
	const expected = (test.expected_failures ?? []).map(({reason, message}) => ({
		nodeType: 'Expected Failure',
		name: reason ?? message,
	}))
	const skip = test.skip_message ? [{nodeType: 'Skip Message', name: test.skip_message}] : []
	return [...failures, ...expected, ...skip]
}

/**
 * The bundle's form of the activities. It joins a screenshot to its activity
 * by time; x86sim names the activity, so its identifier stands in for that.
 */
function toActivities(activities = []) {
	return activities.map(({uuid, title, start, children}) => ({
		title,
		startTime: start,
		attachments: [{timestamp: uuid}],
		childActivities: toActivities(children),
	}))
}

/** Which attempt something happened in, counted from 1: the last begun by then. */
function attemptAt(attempts, time) {
	return Math.max(1, attempts.filter(({started}) => started <= time).length)
}

/** The bundle's node for one attempt at a test that was retried. */
function toRepetition(attempt, index) {
	return {
		name: `Attempt ${index + 1}`,
		nodeType: 'Repetition',
		result: RESULTS[attempt.result],
		durationInSeconds: attempt.duration,
		children: toChildren(attempt),
	}
}

/**
 * Build the report for one shard, or null when no test ran.
 *
 * `screenshotIds` gives the id each screenshot's file is uploaded under.
 */
export function buildX86simReport(results, options) {
	const {screenshotIds = new Map(), x86simVersion, ...rest} = options
	const tests = (results.targets ?? []).flatMap((target) => target.tests ?? [])

	const classes = new Map()
	const activities = new Map()
	const screenshots = new Map()
	for (const test of tests) {
		const className = test.class.split('.').at(-1)
		const name = `${test.name}()`
		const nodeIdentifier = `${className}/${name}`
		// Every test lists its attempts; one that was not retried has a single one.
		const retried = (test.iterations ?? []).length > 1
		const attempts = retried ? test.iterations : [test]
		classes.set(className, [
			...(classes.get(className) ?? []),
			{
				name,
				nodeIdentifier,
				nodeType: 'Test Case',
				result: RESULTS[test.result],
				durationInSeconds: test.duration,
				children: retried ? attempts.map(toRepetition) : toChildren(test),
			},
		])
		activities.set(
			nodeIdentifier,
			attempts.map((_, index) =>
				toActivities(
					(test.activities ?? []).filter(({start}) => attemptAt(attempts, start) === index + 1),
				),
			),
		)
		screenshots.set(
			nodeIdentifier,
			screenshotsOf(test)
				.filter((shot) => screenshotIds.has(shot.path))
				.map((shot) => ({
					repetition: attemptAt(attempts, shot.time),
					timestamp: shot.activity,
					name: shot.name,
					contentType: IMAGE_TYPES[shot.type],
					id: screenshotIds.get(shot.path),
				})),
		)
	}

	return buildReport(
		[...classes].map(([name, children]) => ({name, nodeType: 'Test Suite', children})),
		{
			...rest,
			environmentName: X86SIM_ENVIRONMENT_NAME,
			testRunner: x86simVersion && {name: 'x86sim', version: x86simVersion},
			osVersion: results.runtime?.split('-')[1],
			testsStartedMs: Math.round((results.started_unix ?? 0) * 1000),
			activities,
			screenshots,
			workspace: BUILD_ROOT,
			// Each shard runs on its own machine, one test at a time: one worker.
			parallelIndex: 0,
		},
	)
}

/** The kept screenshots, by the id flakiness.io's report folder names them: the file's SHA-1. */
function readScreenshots(results) {
	const screenshotIds = new Map()
	const files = new Map()
	for (const test of (results.targets ?? []).flatMap((target) => target.tests ?? [])) {
		for (const {path: file} of screenshotsOf(test)) {
			try {
				const id = createHash('sha1').update(fs.readFileSync(file)).digest('hex')
				screenshotIds.set(file, id)
				files.set(id, file)
			} catch (error) {
				console.log(`Could not read ${file}: ${error.message}`)
			}
		}
	}
	return {screenshotIds, files}
}

function main() {
	const [resultsDir, outputDir] = process.argv.slice(2)
	if (!resultsDir || !outputDir) {
		console.error('usage: write-x86sim-flakiness-report.mjs <results folder> <output folder>')
		// A workflow that calls this wrongly is a bug in the workflow.
		process.exit(2)
	}

	let results
	try {
		results = JSON.parse(fs.readFileSync(path.join(resultsDir, 'results.json'), 'utf8'))
	} catch (error) {
		// The phone may never have started, or x86sim have been stopped.
		console.log(`Nothing to report: ${error.message}`)
		return
	}

	const {screenshotIds, files} = readScreenshots(results)
	const report = buildX86simReport(results, {
		shard: `Linux ${process.env.SHARD ?? 'unknown'}`,
		commitId: process.env.GITHUB_SHA,
		url: runUrl(process.env),
		tags: readTestTags('uitests'),
		screenshotIds,
		x86simVersion: process.env.UITEST_RUNNER_VERSION,
	})
	writeReport(report, files, outputDir)
}

if (import.meta.main) {
	main()
}
