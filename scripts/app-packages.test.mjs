import assert from 'node:assert/strict'
import {describe, it} from 'node:test'

import {appPackages} from './app-packages.mjs'

const manifest = {
	name: 'app',
	dependencies: {react: '1.0.0', '@app/colors': 'workspace:*'},
	devDependencies: {babel: '1.0.0', linter: '1.0.0'},
}

const lock = {
	lockfileVersion: '9.0',
	importers: {
		'.': {
			dependencies: {
				react: {specifier: '1.0.0', version: '1.0.0(typings@1.0.0)'},
				'@app/colors': {specifier: 'workspace:*', version: 'link:modules/colors'},
			},
			devDependencies: {
				babel: {specifier: '1.0.0', version: '1.0.0'},
				linter: {specifier: '1.0.0', version: '1.0.0'},
			},
		},
		'modules/colors': {
			dependencies: {alias: {specifier: 'npm:tinycolor@1.0.0', version: 'tinycolor@1.0.0'}},
		},
	},
	packages: {
		'babel@1.0.0': {},
		'fsevents@1.0.0': {},
		'linter@1.0.0': {},
		'parser@1.0.0': {},
		'react@1.0.0': {},
		'tinycolor@1.0.0': {},
		'typings@1.0.0': {},
	},
	snapshots: {
		'babel@1.0.0': {dependencies: {parser: '1.0.0'}, optionalDependencies: {fsevents: '1.0.0'}},
		'fsevents@1.0.0': {},
		'linter@1.0.0': {dependencies: {parser: '1.0.0'}},
		'parser@1.0.0': {},
		'react@1.0.0(typings@1.0.0)': {dependencies: {typings: '1.0.0'}},
		'tinycolor@1.0.0': {},
		'typings@1.0.0': {},
	},
}

describe('appPackages', () => {
	it('keeps what the app, its modules and the named tools need, and nothing else', () => {
		let kept = appPackages(manifest, lock, ['babel'])
		assert.deepEqual(kept.manifest.devDependencies, {babel: '1.0.0'})
		assert.deepEqual(Object.keys(kept.lock.importers['.'].devDependencies), ['babel'])
		assert.deepEqual(Object.keys(kept.lock.packages), [
			'babel@1.0.0',
			'fsevents@1.0.0',
			'parser@1.0.0',
			'react@1.0.0',
			'tinycolor@1.0.0',
			'typings@1.0.0',
		])
		assert.ok('react@1.0.0(typings@1.0.0)' in kept.lock.snapshots)
		assert.ok(!('linter@1.0.0' in kept.lock.snapshots))
	})

	it('comes out the same when only a developer tool changes', () => {
		let newer = JSON.parse(
			JSON.stringify({manifest, lock}).replaceAll('linter@1.0.0', 'linter@2.0.0'),
		)
		newer.manifest.devDependencies.linter = '2.0.0'
		newer.lock.importers['.'].devDependencies.linter = {specifier: '2.0.0', version: '2.0.0'}
		assert.deepEqual(
			appPackages(newer.manifest, newer.lock, ['babel']),
			appPackages(manifest, lock, ['babel']),
		)
	})

	it('refuses a tool that the app does not have', () => {
		assert.throws(() => appPackages(manifest, lock, ['metro']), /metro/u)
	})

	it('refuses a lockfile that lacks a package something needs', () => {
		let broken = structuredClone(lock)
		delete broken.snapshots['parser@1.0.0']
		assert.throws(() => appPackages(manifest, broken, ['babel']), /parser@1\.0\.0/u)
	})
})
