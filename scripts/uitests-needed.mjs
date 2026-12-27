#!/usr/bin/env node
/**
 * Decide whether a pull request's changes, or a push to master's, can reach
 * the UITests at all.
 *
 * Three macOS shards is the most expensive thing a pull request does, and a
 * change to a Markdown file or a Jest test cannot alter what a UITest sees. The
 * rule is deliberately one-sided: only a change we are certain is inert lets
 * the suite be skipped, and anything unrecognised runs it.
 */

import {readFileSync} from 'node:fs'

import {dropInertBumps} from './inert-versions.mjs'

/**
 * Paths that cannot change what the app under test does.
 *
 * Everything absent from this list runs the suite, so a new kind of file is
 * safe by default and adding one here is a deliberate act.
 */
const INERT = [
	/^docs\//u,
	/\.md$/u,
	/(^|\/)__tests__\//u,
	// A node:test file sits beside its subject rather than in __tests__/, so
	// the directory rule above never sees it.
	/\.test\.(mjs|tsx?)$/u,
	/^source\/testing\//u,
	/^source\/__mocks__\//u,
	/^\.vscode\//u,
	/^\.idea\//u,
	/^LICENSE/u,
	/^\.gitignore$/u,
	/^\.gitattributes$/u,
	/^\.editorconfig$/u,
	/^\.oxlintrc\.json$/u,
	/^\.oxfmtrc\.json$/u,
	/^\.prettierignore$/u,
	/^\.claude\//u,
	/^\.superpowers\//u,
	/^renovate\.json$/u,
	/^jest\.config\.js$/u,
	// What mise's npm tools depend on. mise.lock holds a digest of each, so a
	// change here always comes with one there, and that one decides.
	/^\.mise\/locks\//u,
	/^scripts\/jest-setup\.js$/u,
	// What only the Android app builds from; Metro leaves .android files out of
	// the iOS bundle. source/android-ui/ is not here, as shared screens import
	// its symbols.
	/^modules\/[^/]+\/android\//u,
	/^assets\/android\//u,
	/^(modules|source)\/.*\.android\.tsx?$/u,
	// The Mac apps, the radio transcriber and the data editor's helper are
	// programs of their own; the iOS app takes nothing from them.
	/^macos\//u,
	/^scripts\/radio\//u,
	/^scripts\/(build-)?data-editor/u,
]

/**
 * Other workflows cannot affect this one, but this one obviously can.
 */
function isInertWorkflow(file) {
	return file.startsWith('.github/') && file !== '.github/workflows/ios.yml'
}

/**
 * What data/ holds that the app never bundles: it fetches these from the
 * server, and under test it reads recordings of them kept in source/. The lint
 * rule `no-restricted-imports` stops the app importing one.
 *
 * sources.yaml is left out, as the app ships a copy of it
 * (modules/data-sources/bundled.json). A new entry runs the suite until it is
 * listed here, whatever its extension.
 */
const INERT_DATA = new Set([
	'_datasets.yaml',
	'_schemas',
	'_scrapes',
	'a-to-z',
	'breaks.yaml',
	'building-directory',
	'building-hours',
	'bus-times',
	'color-printers.yaml',
	'contact-info',
	'dictionary',
	'faqs.yaml',
	'features.yaml',
	'help',
	'ksto-schedule.yaml',
	'map-categories.yaml',
	'news-styles.css',
	'org-categories.yaml',
	'pause-menu.yaml',
	'privacy.md',
	'student-wages.yaml',
	'student-work-areas.yaml',
	'transportation',
	'webcams',
])

function isInertData(file) {
	return INERT_DATA.has(file.split('/')[1])
}

/**
 * Whether the UITests have to run for this set of changed files.
 * @param {string[]} changedFiles
 * @returns {boolean}
 */
export function uitestsNeeded(changedFiles) {
	// An empty list means the diff could not be worked out, not that nothing
	// changed. Run everything.
	if (changedFiles.length === 0) {
		return true
	}

	return !changedFiles.every((file) =>
		file.startsWith('data/')
			? isInertData(file)
			: isInertWorkflow(file) || INERT.some((pattern) => pattern.test(file)),
	)
}

// A very large pull request's changed-file list can exceed a shell's ARG_MAX,
// so the file goes to this script as a path (one file per line) rather than
// as argv entries the caller would have to chunk.
function main() {
	const listPath = process.argv[2]
	const changedFiles = listPath ? readFileSync(listPath, 'utf8').split('\n').filter(Boolean) : []
	// Nothing left to test means skip, but a list that was empty to begin with
	// means the diff failed, and runs the suite.
	const relevant = dropInertBumps(changedFiles, process.argv[3])
	const needed = changedFiles.length === 0 || (relevant.length > 0 && uitestsNeeded(relevant))

	// The message is not machine-readable, so it goes to stderr; stdout is
	// exactly one line, `needed=true` or `needed=false`, so the workflow can
	// use it as $GITHUB_OUTPUT verbatim without extracting it from anything.
	console.error(needed ? 'UITests are needed.' : 'No changed file can reach the UITests.')
	console.log(`needed=${needed}`)
}

if (import.meta.main) {
	main()
}
