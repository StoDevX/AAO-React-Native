#!/usr/bin/env node
/**
 * Decide whether a pull request's changes, or a push to master's, can reach
 * the Mac data editor.
 *
 * The editor's tests take a macOS runner, which is scarce, and most pull
 * requests touch only the phone app or the data. So a pull request runs them
 * only when it edits the editor itself. A push to master also runs them for
 * the files that the editor shares with the rest of the repo. The rule is the
 * reverse of the UI-test gate's: those files are listed and anything else skips.
 * The test beside this file builds the helper's bundle and fails when the
 * bundle reads a file this list misses.
 */

import {readFileSync} from 'node:fs'

import {dropInertBumps, INERT_TOOLS} from './inert-versions.mjs'

/** The editor, and the scripts that are its own. */
const EDITOR = [
	/^macos\/DataEditor\//u,
	/^scripts\/(build-)?data-editor/u,
	/^\.github\/workflows\/data-editor\.yml$/u,
]

/** What else the editor, its helper or its toolchain read. */
const SHARED = [
	/^modules\/schedules\//u,
	/^modules\/colors\/gradients\.ts$/u,
	/^scripts\/(bundle-data|bundle-images|build-faqs|build-sources|convert-data-file|data-entries|data-problems|junk|make-images|paths|schedule-data|validate\.mjs|validate-schedules)/u,
	/^mise\.(lock|toml)$/u,
	/^package\.json$/u,
	/^pnpm-lock\.yaml$/u,
]

/**
 * What the tests open in the editor, and check exact values from. The weekly
 * scrapes change these.
 */
const TEST_DATA = [/^data\//u, /^images\//u]

/**
 * Whether the data editor's tests have to run for this set of changed files.
 * @param {string[]} changedFiles
 * @param {{push?: boolean}} [options] `push` for a push to master, rather than a pull request
 * @returns {boolean}
 */
export function dataEditorTestsNeeded(changedFiles, {push = false} = {}) {
	// An empty list means the diff could not be worked out, not that nothing
	// changed. Run everything.
	if (changedFiles.length === 0) {
		return true
	}

	const inputs = push ? [...EDITOR, ...SHARED, ...TEST_DATA] : EDITOR
	return changedFiles.some((file) => inputs.some((pattern) => pattern.test(file)))
}

// The list goes to this script as a path, one file per line, for the same
// reason as uitests-needed.mjs: a large pull request's list can exceed ARG_MAX.
function main() {
	const listPath = process.argv[2]
	const changedFiles = listPath ? readFileSync(listPath, 'utf8').split('\n').filter(Boolean) : []
	// The editor formats with oxfmt and reads YAML with js-yaml, so for it every
	// package counts. Of the tools, xcodegen writes its project.
	const relevant = dropInertBumps(changedFiles, process.argv[3], {
		tools: INERT_TOOLS.filter((tool) => tool !== 'xcodegen'),
		packages: [],
	})
	const needed =
		changedFiles.length === 0 ||
		(relevant.length > 0 &&
			dataEditorTestsNeeded(relevant, {push: process.argv.includes('--push')}))

	console.error(
		needed ? 'The data editor tests are needed.' : 'No changed file can reach the data editor.',
	)
	console.log(`needed=${needed}`)
}

if (import.meta.main) {
	main()
}
