#!/usr/bin/env node
/**
 * Estimate how a pull request changes the size of the native app, from the
 * app that Linux builds with Nix.
 *
 * That is a Debug build for the simulator, several times the size of what an
 * iPhone installs, so only the change against master's own such build means
 * anything. app-size.mjs measures the real size, on master, with Xcode. The
 * JS bundle and its images are left out: js-size.mjs measures those.
 */

import {readFileSync, writeFileSync} from 'node:fs'
import {basename} from 'node:path'
import {parseArgs} from 'node:util'

import {groupFiles, listFiles} from './app-size.mjs'
import {wrapBlock} from './comment-blocks.mjs'
import {diffGroups} from './diff.mjs'
import {formatBytes, formatDelta} from './format.mjs'
import {collapsedTable, moversTable} from './render.mjs'

/** Bumped whenever the estimate's shape, or what it counts, changes. */
const VERSION = 1

/** Growth over this gets a warning, which fails nothing. */
const GROWTH_WARNING_BYTES = 500 * 1024

/** What Metro makes: the bundle, its source map and the images it packs. */
const FROM_METRO = /^(main\.jsbundle(\.map)?$|assets\/)/u

const FULL_SHA = /^[0-9a-f]{40}$/u

/** A group's name as it may appear in the comment: nothing that ends a cell or mentions someone. */
const SAFE_NAME = /^[\w .()/+-]{1,200}$/u

/** Measures the `.app` at `dir`, built from commit `sha`. */
export function measureApp(dir, sha) {
	let executable = basename(dir, '.app')
	let files = listFiles(dir).filter(({path}) => !FROM_METRO.test(path))
	if (!files.some(({path}) => path === executable)) {
		throw new Error(`${dir} has no main binary named ${executable}.`)
	}
	return {version: VERSION, sha, byGroup: groupFiles(files, executable)}
}

/** Reads an estimate, or returns null for anything that is not one at this version. */
export function readEstimate(path) {
	let parsed
	try {
		parsed = JSON.parse(readFileSync(path, 'utf8'))
	} catch {
		return null
	}
	let byGroup = parsed?.byGroup
	let isEstimate =
		parsed?.version === VERSION &&
		FULL_SHA.test(parsed.sha) &&
		typeof byGroup === 'object' &&
		byGroup !== null &&
		!Array.isArray(byGroup) &&
		Object.values(byGroup).every((bytes) => Number.isFinite(bytes))
	return isEstimate ? parsed : null
}

const short = (sha) => `\`${sha.slice(0, 7)}\``

/**
 * The comment's block for a pull request's estimate and the one to compare it
 * with, which is null when there is none. `baseSha` is the commit the pull
 * request is based on; `baseline` can come from an older one, on master.
 */
export function buildBlock({head, baseline, baseSha}) {
	let lines = ['### App size estimate', '']
	if (baseline === null) {
		lines.push(`No estimate for master to compare ${short(head.sha)} with.`)
		return wrapBlock('app-size-estimate', lines)
	}

	let changes = diffGroups(baseline.byGroup, head.byGroup)
	let delta = changes.reduce((sum, change) => sum + change.delta, 0)
	if (changes.every((change) => change.delta === 0)) {
		lines.push(`No change to native code and resources at ${short(head.sha)}.`, '')
	} else {
		let rows = changes.filter((change) => SAFE_NAME.test(change.name))
		lines.push(
			`**${formatDelta(delta)}** of native code and resources at ${short(head.sha)}.`,
			'',
			// With an older baseline, the growth may not be this pull request's.
			...(delta > GROWTH_WARNING_BYTES && baseline.sha === baseSha
				? [
						'> [!WARNING]',
						`> That is over ${formatBytes(GROWTH_WARNING_BYTES)}. It fails nothing, but check that it is meant.`,
						'',
					]
				: []),
			...moversTable('Changed most', rows),
			...collapsedTable('groups', 'Group', rows, false),
		)
	}
	let notes = [
		'From the Debug simulator build that Linux makes, without the JS bundle and its images. Expect a different figure, usually a smaller one, on an iPhone; master measures that after the merge.',
	]
	if (baseSha && baseline.sha !== baseSha) {
		notes.unshift(
			`Compared with master at ${short(baseline.sha)}, older than this PR's base ${short(baseSha)}: what changed between them is counted here.`,
		)
	}
	lines.push(`<sub>${notes.join(' ')}</sub>`)
	return wrapBlock('app-size-estimate', lines)
}

/**
 * `measure <app> <out>` writes the estimate of the commit in APP_SIZE_SHA;
 * `render <out>` writes the block for `--head` and `--baseline`.
 */
function main() {
	let [command, ...args] = process.argv.slice(2)
	let {values, positionals} = parseArgs({
		args,
		allowPositionals: true,
		options: {
			head: {type: 'string'},
			baseline: {type: 'string', default: ''},
			'base-sha': {type: 'string', default: ''},
		},
	})
	if (command === 'measure') {
		let sha = process.env.APP_SIZE_SHA
		if (!sha) {
			throw new Error('APP_SIZE_SHA is not set.')
		}
		let [app, out] = positionals
		writeFileSync(out, `${JSON.stringify(measureApp(app, sha), null, '\t')}\n`)
	} else if (command === 'render') {
		let head = readEstimate(values.head)
		if (head === null) {
			throw new Error(`${values.head} is not an estimate.`)
		}
		let baseline = readEstimate(values.baseline)
		let block = buildBlock({head, baseline, baseSha: values['base-sha']})
		writeFileSync(positionals[0], `${block}\n`)
	} else {
		console.error('usage: app-size-estimate.mjs measure|render …')
		process.exit(2)
	}
}

if (import.meta.main) {
	main()
}
