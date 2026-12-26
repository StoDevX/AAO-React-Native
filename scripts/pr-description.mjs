#!/usr/bin/env node
/**
 * Decide whether a pull request's description says anything.
 *
 * Most descriptions here do not follow the template, and need not: any text is
 * enough. One that keeps the template's "How I checked" section has to fill it
 * in, so an empty form cannot stand in for an answer.
 */

import {readFileSync} from 'node:fs'

const HEADING = /^(#{1,6})\s+(.*?)\s*#*\s*$/u

/** The template's label for what went unverified, with nothing after it. */
const BARE_NOT_CHECKED = /^\*\*Not checked:?\*\*:?$/iu

/** Whether a line is blank, a heading, or a bold label waiting for its text. */
function isFiller(line) {
	return line === '' || HEADING.test(line) || /^\*\*[^*]+(:\*\*|\*\*:)$/u.test(line)
}

/** The lines under the heading `title`, up to the next heading at its level or above; null without one. */
function sectionLines(lines, title) {
	const start = lines.findIndex((line) => HEADING.exec(line)?.[2].toLowerCase() === title)
	if (start === -1) {
		return null
	}
	const level = HEADING.exec(lines[start])[1].length
	const rest = lines.slice(start + 1)
	const end = rest.findIndex((line) => (HEADING.exec(line)?.[1].length ?? Infinity) <= level)
	return end === -1 ? rest : rest.slice(0, end)
}

/** What is wrong with a description, as a sentence for its author, or null when nothing is. */
export function descriptionProblem(body) {
	const lines = body
		.replaceAll(/<!--[\s\S]*?(-->|$)/gu, '')
		.split(/\r?\n/u)
		.map((line) => line.trim())

	if (lines.every(isFiller)) {
		return 'This pull request has no description. Add one saying what changed and why.'
	}

	const checked = sectionLines(lines, 'how i checked')
	if (checked === null) {
		return null
	}

	const label = checked.findIndex((line) => BARE_NOT_CHECKED.test(line))
	const done = label === -1 ? checked : checked.slice(0, label)
	if (done.every(isFiller)) {
		return '"How I checked" is empty. Say what you ran or did, and what you saw.'
	}
	if (label !== -1 && checked.slice(label + 1).every(isFiller)) {
		return '"Not checked" is empty. Say what you could not check, or "Nothing" if that is true.'
	}
	return null
}

function main() {
	const problem = descriptionProblem(readFileSync(0, 'utf8'))
	if (problem) {
		console.log(`::error::${problem} This check passes once you edit the description.`)
		process.exitCode = 1
	}
}

if (import.meta.main) {
	main()
}
