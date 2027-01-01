#!/usr/bin/env node
/**
 * Say what the UI tests on Linux found, for ios.yml to decide whether the Macs
 * must run them: `passed`, `failed`, or `none` when something other than a
 * test went wrong, such as a phone that never started.
 *
 *   linux-uitest-verdict.mjs shard <logs folder> <outcome of the test step>
 *   linux-uitest-verdict.mjs combine <folder of the shards' verdicts> <matrix>
 *
 * Anything unexpected is `none`, which costs a run on the Macs and hides
 * nothing. The UI-test job installs no packages, so this imports only Node's.
 */

import fs from 'node:fs'
import path from 'node:path'

/** One shard's verdict, from its test step's outcome and x86sim's results. */
export function shardVerdict(outcome, results) {
	const tests = (results?.targets ?? []).flatMap((target) => target.tests ?? [])
	if (tests.length === 0) {
		return 'none'
	}
	if (outcome === 'success') {
		return 'passed'
	}
	// A test that was retried is listed once, with the result of its last attempt.
	return tests.some((test) => test.result === 'failed') ? 'failed' : 'none'
}

/** The whole suite's verdict, from those of the shards that left one. */
export function combineVerdicts(verdicts, shardCount) {
	if (verdicts.includes('failed')) {
		return 'failed'
	}
	const all = shardCount > 0 && verdicts.length === shardCount
	return all && verdicts.every((verdict) => verdict === 'passed') ? 'passed' : 'none'
}

/** The results of the newest run under `logs`, or null if it left none. */
function readResults(logs) {
	try {
		const newest = fs.readdirSync(logs).sort().at(-1)
		return JSON.parse(fs.readFileSync(path.join(logs, newest, 'results.json'), 'utf8'))
	} catch (error) {
		console.error(`No results: ${error.message}`)
		return null
	}
}

function main() {
	const [command, folder, argument] = process.argv.slice(2)
	if (command === 'shard' && argument) {
		console.log(shardVerdict(argument, readResults(folder)))
	} else if (command === 'combine' && argument) {
		const files = fs.existsSync(folder) ? fs.readdirSync(folder, {recursive: true}) : []
		const verdicts = files
			.filter((file) => file.endsWith('.txt'))
			.map((file) => fs.readFileSync(path.join(folder, file), 'utf8').trim())
		console.log(combineVerdicts(verdicts, JSON.parse(argument).include.length))
	} else {
		console.error(
			'usage: linux-uitest-verdict.mjs shard <logs> <outcome> | combine <folder> <matrix>',
		)
		process.exit(2)
	}
}

if (import.meta.main) {
	main()
}
