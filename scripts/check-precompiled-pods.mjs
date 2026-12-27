#!/usr/bin/env node

// Expo's `pod install` downloads compiled copies of some libraries, and
// builds one from source when it finds no copy, with nothing but a line in the
// log to say so. This turns that into an error for the libraries named:
//
//   node scripts/check-precompiled-pods.mjs <pod install log> <pod name>...

import fs from 'node:fs'
import {pathToFileURL} from 'node:url'
import {stripVTControlCharacters} from 'node:util'

const HEADING = /\[Expo-precompiled\] Precompiled modules:/u
const PRECOMPILED = /\[Expo-precompiled\]\s+📦 (?<pod>\S+)/u

/**
 * The pods the summary at the end of `pod install` lists as precompiled, or
 * null when the log has no summary. One built from source is usually
 * missing from the summary rather than marked in it.
 */
export function precompiledPods(log) {
	let lines = stripVTControlCharacters(log).split('\n')
	let heading = lines.findIndex((line) => HEADING.test(line))
	if (heading === -1) {
		return null
	}
	return lines.slice(heading + 1).flatMap((line) => PRECOMPILED.exec(line)?.groups.pod ?? [])
}

/** What is wrong with the log, or null when every pod in `names` came precompiled. */
export function precompiledProblem(log, names) {
	let found = precompiledPods(log)
	if (found === null) {
		return "pod install printed no summary of precompiled modules, so this cannot tell which it used. Expo may have changed its log's wording."
	}
	let missing = names.filter((name) => !found.includes(name))
	if (missing.length === 0) {
		return null
	}
	return `Not precompiled: ${missing.join(', ')}. Expo may not publish a copy for the versions installed; the pod install log says where it looked.`
}

function main([logPath, ...names]) {
	if (logPath === undefined || names.length === 0) {
		console.error('usage: check-precompiled-pods.mjs <pod install log> <pod name>...')
		process.exit(2)
	}
	let problem = precompiledProblem(fs.readFileSync(logPath, 'utf-8'), names)
	if (problem !== null) {
		console.log(`::error::${problem}`)
		process.exit(1)
	}
	console.log(`Precompiled: ${names.join(', ')}`)
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
	main(process.argv.slice(2))
}
