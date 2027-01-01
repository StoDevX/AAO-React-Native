#!/usr/bin/env node
/**
 * The parts of the pull request report's comment that other jobs write. They
 * finish after the rest of the report, or before it, so each has markers of
 * its own by which it is replaced, and by which a new report keeps it.
 */

import {readFileSync} from 'node:fs'

/** Every block, in the order a new report puts them. */
const BLOCKS = ['uitest-report', 'app-size-estimate']

const startOf = (name) => `<!-- aao-${name} -->`
const endOf = (name) => `<!-- /aao-${name} -->`

/** The lines of block `name`, between its markers. */
export function wrapBlock(name, lines) {
	return [startOf(name), ...lines, endOf(name)].join('\n')
}

/** Block `name` inside `comment`, or null when it has none. */
export function extractBlock(comment, name) {
	let start = comment.indexOf(startOf(name))
	let end = comment.indexOf(endOf(name), start)
	if (start === -1 || end === -1) {
		return null
	}
	return comment.slice(start, end + endOf(name).length)
}

/** `comment` with `block` in place of the one it has, or at its end when it has none. */
export function spliceBlock(comment, block) {
	let name = BLOCKS.find((candidate) => block.startsWith(startOf(candidate)))
	if (name === undefined) {
		throw new Error(`This is not a report block: ${block.slice(0, 80)}`)
	}
	let existing = extractBlock(comment, name)
	if (existing !== null) {
		return comment.replace(existing, () => block)
	}
	return `${comment.replace(/\n+$/u, '')}\n\n${block}\n`
}

/** `fresh` with every block that `old` has. */
export function carryBlocks(old, fresh) {
	return BLOCKS.map((name) => extractBlock(old, name))
		.filter((block) => block !== null)
		.reduce(spliceBlock, fresh)
}

/**
 * `splice <comment> <block>` prints the comment with the block in it;
 * `carry <old> <fresh>` prints the fresh comment with the old one's blocks.
 */
function main() {
	let [command, ...paths] = process.argv.slice(2)
	let [first, second] = paths.map((path) => readFileSync(path, 'utf8'))
	if (command === 'splice') {
		process.stdout.write(spliceBlock(first, second.trim()))
	} else if (command === 'carry') {
		process.stdout.write(carryBlocks(first, second))
	} else {
		console.error('usage: comment-blocks.mjs splice|carry …')
		process.exit(2)
	}
}

if (import.meta.main) {
	main()
}
