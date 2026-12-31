#!/usr/bin/env node
/**
 * Tell a version bump that cannot reach the iOS app from one that can.
 *
 * `mise.toml` and `pnpm-lock.yaml` pin the tools that build the app beside ones
 * that only lint or release it, and `Gemfile.lock` names Bundler beside
 * CocoaPods, so their names alone say nothing. This blanks the versions listed
 * below out of such a file: if what is left is the same before and after a
 * change, the change cannot reach the app.
 *
 * The rule is one-sided. A tool or package not listed counts, and so does
 * anything else in these files, down to a comment.
 */

import {execFileSync} from 'node:child_process'
import {createHash} from 'node:crypto'
import {readFileSync} from 'node:fs'

/**
 * Tools in mise.toml whose new version needs no Mac to check.
 *
 * Most never touch the app. Ruby and Bundler only run CocoaPods, and nothing of
 * theirs ends up in it, so what a new version can break is `pod install`, which
 * the CocoaPods job in check.yml runs on Linux. CocoaPods itself writes the
 * project Xcode builds, so the gems in Gemfile.lock count, and only the Bundler
 * version at its end does not. The flakiness CLI uploads results on the Macs
 * too, but gates nothing there, and check.yml's uploads run it on Linux.
 */
export const INERT_TOOLS = [
	'aqua:mgdm/htmlq',
	'gem:bundler',
	'github:cameroncooke/AXe',
	'hk',
	'npm:@changesets/cli',
	'npm:flakiness',
	'npm:source-map-explorer',
	'oxipng',
	'ruby',
	'shellcheck',
	'xcodegen',
	'zizmor',
]

/**
 * npm packages whose update alone does not need the UI tests.
 *
 * js-yaml is the one the app ships. It writes the text of the dictionary and
 * building-hours reports, which Jest checks and no UI test sends, and the
 * scripts read data/ with it. The nightly run is what would catch a version
 * that fails to load on a device.
 */
export const INERT_PACKAGES = [
	'@jest/globals',
	'@types/jest',
	'babel-jest',
	'jest',
	'js-yaml',
	'oxfmt',
	'oxlint',
	'oxlint-tsgolint',
]

const unquote = (text) => text.replace(/^(['"])(.*)\1$/u, '$2')

/** The package an entry like `js-yaml@4` or `'@babel/core@'` names. */
function packageName(key) {
	return /^(@?[^@]+)/u.exec(key)?.[1] ?? key
}

/** Blanks the version in a tool's line: `hk = "2.19.0"` or `hk = { version = "2.19.0", … }`. */
function maskMiseToml(text, {tools}) {
	let table = ''
	return text
		.split('\n')
		.map((line) => {
			table = /^\[(.+)\]$/u.exec(line)?.[1] ?? table
			let [, key, value] = /^(\S+) = (".*"|\{.*\})$/u.exec(line) ?? []
			let tool =
				table === 'tools'
					? unquote(key ?? '')
					: key === 'version' && table.startsWith('tools.')
						? unquote(table.slice('tools.'.length))
						: ''
			if (!value || !tools.includes(tool)) {
				return line
			}
			return value.startsWith('{')
				? line.replace(/(?<=[{,] *version = )"[^"]*"/u, '""')
				: `${key} = ""`
		})
		.join('\n')
}

/** Drops the listed tools' tables: `[[tools.hk]]`, `[tools.hk."platforms.…"]`. */
function maskMiseLock(text, {tools}) {
	let dropping = false
	return text
		.split('\n')
		.filter((line) => {
			if (line.startsWith('[')) {
				let [, quoted, bare] = /^\[+tools\.(?:"([^"]+)"|([^.\]]+))/u.exec(line) ?? []
				dropping = tools.includes(quoted ?? bare)
			}
			return !dropping
		})
		.join('\n')
}

/** Drops the `BUNDLED WITH` section, which names the Bundler that runs. */
function maskGemfileLock(text, {tools}) {
	return tools.includes('gem:bundler') ? text.replace(/\nBUNDLED WITH\n +\S+\n/u, '') : text
}

function maskPackageJson(text, {packages}) {
	let manifest = JSON.parse(text)
	for (let kind of ['dependencies', 'devDependencies']) {
		for (let name of packages) {
			if (manifest[kind]?.[name]) {
				manifest[kind][name] = ''
			}
		}
	}
	return JSON.stringify(manifest)
}

/** Blanks `js-yaml: '5.5.0'` in the catalog and `'js-yaml@3': …` in the overrides. */
function maskWorkspace(text, {packages}) {
	let section = ''
	return text
		.split('\n')
		.map((line) => {
			section = /^(\w+):/u.exec(line)?.[1] ?? section
			let [, key] = /^ {2}('[^']+'|[^\s'#][^\s:]*): \S/u.exec(line) ?? []
			let masked =
				key &&
				(section === 'catalog' || section === 'overrides') &&
				packages.includes(packageName(unquote(key)))
			return masked ? `  ${key}:` : line
		})
		.join('\n')
}

/** Splits lines into the entries that start at `indent` spaces, by key. */
function entries(lines, indent) {
	let found = new Map()
	let current
	let header = new RegExp(`^ {${indent}}('[^']+'|[^\\s'][^\\s]*?):(?: (.*))?$`, 'u')
	for (let line of lines) {
		let match = header.exec(line)
		if (match) {
			current = {value: match[2] ?? '', lines: []}
			found.set(unquote(match[1]), current)
		} else if (line !== '') {
			if (!current) {
				throw new Error(`pnpm-lock.yaml: no entry for "${line}"`)
			}
			current.lines.push(line)
		}
	}
	return found
}

/** Drops each `(jest@30.5.2(…))` that a listed package adds to a resolution. */
function dropPeers(text, packages) {
	let out = ''
	for (let i = 0; i < text.length; i++) {
		if (text[i] === '(' && packages.includes(packageName(text.slice(i + 1)))) {
			let depth = 0
			do {
				depth += text[i] === '(' ? 1 : text[i] === ')' ? -1 : 0
				i++
			} while (depth > 0 && i < text.length)
			i--
		} else {
			out += text[i]
		}
	}
	return out
}

/**
 * Rewrites the lockfile as what is installed without the listed packages:
 * everything reachable from the workspace's packages except through them. A
 * dependency that only Jest brings goes with Jest; one the app shares stays.
 */
function maskPnpmLock(text, {packages}) {
	let sections = entries(text.split('\n'), 0)
	let listed = (key) => packages.includes(packageName(key))
	let section = (name) => {
		if (!sections.has(name)) {
			throw new Error(`pnpm-lock.yaml has no ${name}`)
		}
		return entries(sections.get(name).lines, 2)
	}
	let [importers, resolved, snapshots] = ['importers', 'packages', 'snapshots'].map(section)

	let out = []
	for (let [name, {value, lines}] of sections) {
		if (name === 'catalogs') {
			for (let [catalog, {lines: pins}] of entries(lines, 2)) {
				for (let [key, pin] of entries(pins, 4)) {
					out.push([name, catalog, key, listed(key) ? '' : pin.lines])
				}
			}
		} else if (name === 'overrides') {
			for (let [key, pin] of entries(lines, 2)) {
				out.push([name, key, listed(key) ? '' : pin.value])
			}
		} else if (!['importers', 'packages', 'snapshots'].includes(name)) {
			out.push([name, value, lines])
		}
	}

	let queue = []
	let reach = (name, version) => {
		if (version.startsWith('link:')) {
			return
		}
		// An aliased dependency's version is the whole key of what it points at.
		let key = snapshots.has(version) ? version : `${name}@${version}`
		if (!snapshots.has(key)) {
			throw new Error(`pnpm-lock.yaml has no snapshot of ${key}`)
		}
		queue.push(key)
	}

	for (let [importer, {lines}] of importers) {
		for (let [kind, {lines: deps}] of entries(lines, 4)) {
			for (let [name, {lines: pin}] of entries(deps, 6)) {
				if (listed(name)) {
					out.push([importer, kind, name])
					continue
				}
				let fields = entries(pin, 8)
				let version = unquote(fields.get('version').value)
				out.push([
					importer,
					kind,
					name,
					fields.get('specifier').value,
					dropPeers(version, packages),
				])
				reach(name, version)
			}
		}
	}

	let seen = new Set()
	while (queue.length > 0) {
		let key = queue.pop()
		if (seen.has(key)) {
			continue
		}
		seen.add(key)
		let kept = []
		for (let [field, {value, lines}] of entries(snapshots.get(key).lines, 4)) {
			if (!field.endsWith('ependencies') || field.startsWith('transitive')) {
				kept.push([field, value, lines])
				continue
			}
			for (let [name, dep] of entries(lines, 6)) {
				if (!listed(name)) {
					let version = unquote(dep.value)
					kept.push([field, name, dropPeers(version, packages)])
					reach(name, version)
				}
			}
		}
		let bare = key.replace(/\(.*$/u, '')
		out.push([dropPeers(key, packages), kept, resolved.get(bare)?.lines ?? ''])
	}

	return out
		.map((entry) => JSON.stringify(entry))
		.sort()
		.join('\n')
}

const MASKS = {
	'Gemfile.lock': maskGemfileLock,
	'mise.lock': maskMiseLock,
	'mise.toml': maskMiseToml,
	'package.json': maskPackageJson,
	'pnpm-lock.yaml': maskPnpmLock,
	'pnpm-workspace.yaml': maskWorkspace,
}

/**
 * A pin file's text without the versions that cannot reach the app.
 * @param {string} file one of the names in `MASKS`
 * @param {string} text
 * @param {{tools?: string[], packages?: string[]}} [inert]
 * @returns {string}
 */
export function maskInertVersions(
	file,
	text,
	{tools = INERT_TOOLS, packages = INERT_PACKAGES} = {},
) {
	return MASKS[file](text, {tools, packages})
}

const git = (...args) =>
	execFileSync('git', args, {encoding: 'utf8', maxBuffer: 2 ** 28, stdio: 'pipe'})

/**
 * Leaves out of `files` the pin files that changed only in versions that
 * cannot reach the app.
 * @param {string[]} files
 * @param {string | undefined} range what they changed over, as `git diff` takes it: `a..b` or `a...b`
 * @param {{tools?: string[], packages?: string[]}} [inert]
 * @returns {string[]}
 */
export function dropInertBumps(files, range, inert) {
	if (!range) {
		return files
	}
	let [from, to] = range.split(/\.{2,3}/u)
	return files.filter((file) => {
		if (!Object.hasOwn(MASKS, file)) {
			return true
		}
		try {
			let base = range.includes('...') ? git('merge-base', from, to).trim() : from
			let [before, after] = [base, to].map((commit) =>
				maskInertVersions(file, git('show', `${commit}:${file}`), inert),
			)
			return before !== after
		} catch (error) {
			// A file added, removed or in a shape this cannot read counts as changed.
			console.error(`Could not compare ${file}: ${error.message}`)
			return true
		}
	})
}

/**
 * A hash of every pin the iOS build reads, for its cache key. package.json's
 * own version is left out: it only stamps CFBundleShortVersionString, and
 * changes on every release.
 */
function buildFingerprint() {
	let hash = createHash('sha256')
	let files = ['Gemfile.lock', 'mise.toml', 'package.json', 'pnpm-lock.yaml', 'pnpm-workspace.yaml']
	for (let file of files) {
		let text = readFileSync(file, 'utf8')
		if (file === 'package.json') {
			let {version: _, ...manifest} = JSON.parse(text)
			text = JSON.stringify(manifest)
		}
		hash.update(`${file}\n${maskInertVersions(file, text)}\n`)
	}
	return hash.digest('hex')
}

if (import.meta.main) {
	console.log(`fingerprint=${buildFingerprint()}`)
}
