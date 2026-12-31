import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {describe, it} from 'node:test'

import {INERT_PACKAGES, INERT_TOOLS, maskInertVersions} from './inert-versions.mjs'
import {REPO_ROOT} from './paths.mjs'

let read = (file) => fs.readFileSync(path.join(REPO_ROOT, file), 'utf8')

/**
 * Whether a change to one of the repo's own files still shows once the inert
 * versions are blanked. Real files, so a format these cannot read fails here.
 */
function shows(file, change, inert) {
	let before = read(file)
	let after = change(before)
	assert.notEqual(after, before, `the change to ${file} should change it`)
	return maskInertVersions(file, before, inert) !== maskInertVersions(file, after, inert)
}

/** Moves every resolution of a package to a version it has never had. */
function bump(name) {
	let resolved = new RegExp(`(^|[\\s'(])(${name}@)\\d+\\.[^\\s:'()]*`, 'gmu')
	let dependency = new RegExp(`^( +'?${name}'?: '?)\\d[^\\s'()]*`, 'gmu')
	let pin = new RegExp(`^( +'?${name}'?:\\n +specifier: )\\S+(\\n +version: )[^\\s()]+`, 'gmu')
	return (text) =>
		text
			.replaceAll(resolved, (_, start, key) => `${start}${key}99.0.0`)
			.replaceAll(dependency, (_, key) => `${key}99.0.0`)
			.replaceAll(pin, (_, specifier, version) => `${specifier}99.0.0${version}99.0.0`)
}

describe('mise files', () => {
	/** Sets a new version on the first line that matches. */
	let retool = (line) => (text) =>
		text.replace(line, (match) => match.replace(/"[^"]+"$/u, '"99.0.0"'))

	it('hide a new version of a tool that needs no Mac to check', () => {
		assert.equal(shows('mise.toml', retool(/^ruby = .*$/mu)), false)
		assert.equal(shows('mise.toml', retool(/^"gem:bundler" = .*$/mu)), false)
		assert.equal(shows('mise.toml', retool(/^hk = .*$/mu)), false)
		assert.equal(shows('mise.toml', retool(/^"npm:@changesets\/cli" = .*$/mu)), false)
		assert.equal(shows('mise.lock', retool(/(?<=^\[\[tools\.hk\]\]\n)version = .*$/mu)), false)
	})

	it('hide the version in a listed tool’s inline table, but nothing else there', () => {
		let version = (text) =>
			text.replace(/(?<=^"npm:flakiness" = \{ version = )"[^"]+"/mu, '"99.0.0"')
		assert.equal(shows('mise.toml', version), false)
		let tools = INERT_TOOLS.filter((tool) => tool !== 'npm:flakiness')
		assert.equal(shows('mise.toml', version, {tools}), true)

		let option = (text) =>
			text.replace(/(?<=^"npm:flakiness" = .*allow_low_downloads = )true/mu, 'false')
		assert.equal(shows('mise.toml', option), true)
	})

	it('show a new version of a tool that builds the app', () => {
		for (let tool of ['node', 'pnpm']) {
			assert.equal(shows('mise.toml', retool(new RegExp(`^${tool} = .*$`, 'mu'))), true, tool)
		}
		assert.equal(shows('mise.lock', retool(/(?<=^\[\[tools\.node\]\]\n)version = .*$/mu)), true)
	})

	it('hide the version in a listed tool’s own table, but nothing else there', () => {
		let version = retool(/(?<=^\[tools\.xcodegen\]\n)version = .*$/mu)
		assert.equal(shows('mise.toml', version), false)
		let tools = INERT_TOOLS.filter((tool) => tool !== 'xcodegen')
		assert.equal(shows('mise.toml', version, {tools}), true)

		let os = (text) =>
			text.replace(/(?<=^\[tools\.xcodegen\]\nversion = .*\n)os = .*$/mu, 'os = []')
		assert.equal(shows('mise.toml', os), true)
	})

	it('show a changed task', () => {
		let task = (text) => text.replace(/(?<=^\[tasks\.tsc\]\n(?:.*\n)*?)run = .*$/mu, 'run = "true"')
		assert.equal(shows('mise.toml', task), true)
	})
})

describe('Gemfile.lock', () => {
	let gems = read('Gemfile.lock').replace(/\nBUNDLED WITH\n.*\n/u, '')
	let bundledWith = (version) => `${gems}\nBUNDLED WITH\n  ${version}\n`
	let mask = (text, inert) => maskInertVersions('Gemfile.lock', text, inert)

	it('hides the Bundler version, and whether there is one', () => {
		assert.equal(mask(bundledWith('99.0.0')), mask(bundledWith('4.1.4')))
		assert.equal(mask(bundledWith('4.1.4')), mask(gems))
	})

	it('shows the Bundler version once Bundler is not listed', () => {
		let inert = {tools: INERT_TOOLS.filter((tool) => tool !== 'gem:bundler')}
		assert.notEqual(mask(bundledWith('99.0.0'), inert), mask(bundledWith('4.1.4'), inert))
	})

	it('shows a new version of a gem', () => {
		let cocoapods = (text) => text.replace(/(?<=^ {4}cocoapods \()[^)]+/mu, '99.0.0')
		assert.equal(shows('Gemfile.lock', cocoapods), true)
	})
})

describe('npm files', () => {
	it('hide a new version of each listed package', () => {
		for (let name of INERT_PACKAGES) {
			assert.equal(shows('pnpm-lock.yaml', bump(name)), false, name)
		}
		let manifest = (text) => text.replace(/(?<="oxlint": ")[^"]+/u, '99.0.0')
		assert.equal(shows('package.json', manifest), false)
		let catalog = (text) => text.replaceAll(/(?<=^ {2}js-yaml: ')[^']+/gmu, '99.0.0')
		assert.equal(shows('pnpm-workspace.yaml', catalog), false)
	})

	it('show a new version of anything else', () => {
		for (let name of ['react-native', 'zustand', 'expo']) {
			assert.equal(shows('pnpm-lock.yaml', bump(name)), true, name)
		}
		let manifest = (text) => text.replace(/(?<="zustand": ")[^"]+/u, '99.0.0')
		assert.equal(shows('package.json', manifest), true)
	})

	it('hide a package only Jest brings, and show one Metro uses too', () => {
		assert.equal(shows('pnpm-lock.yaml', bump('jest-circus')), false)
		assert.equal(shows('pnpm-lock.yaml', bump('jest-worker')), true)
	})

	it('show a changed patch, whose checksum the lockfile holds', () => {
		let patch = (text) =>
			text.replace(/(?<=^ {2}react-native@[\d.]+: )[0-9a-f]{64}$/mu, '0'.repeat(64))
		assert.equal(shows('pnpm-lock.yaml', patch), true)
	})
})
