import assert from 'node:assert/strict'
import {describe, it} from 'node:test'

import {
	binaryTarget,
	hermesVersion,
	installedVersion,
	isPinned,
	reportedHash,
	sentryCocoaVersion,
	staleSwiftPackages,
	swiftPackageVersions,
} from './nix-pins.mjs'

describe('installedVersion', () => {
	let lockfile = {
		importers: {
			'.': {
				dependencies: {
					'react-native': {
						specifier: 'catalog:',
						version: '0.88.2(patch_hash=5ca8)(react@19.3.0(supports-color@8.1.1))',
					},
				},
				devDependencies: {oxfmt: {specifier: '1.2.3', version: '1.2.3'}},
			},
			'modules/other': {dependencies: {delay: {specifier: '6.0.0', version: '6.0.0'}}},
		},
	}

	it('leaves out the patch and the peers pnpm appends', () => {
		assert.equal(installedVersion(lockfile, 'react-native'), '0.88.2')
	})

	it('reads development dependencies', () => {
		assert.equal(installedVersion(lockfile, 'oxfmt'), '1.2.3')
	})

	it('refuses a package that only a module asks for', () => {
		assert.throws(() => installedVersion(lockfile, 'delay'), /delay/u)
	})
})

describe('the versions packages name in their own files', () => {
	it('finds the Hermes that React Native asks for', () => {
		assert.equal(
			hermesVersion('# Hermes\nHERMES_VERSION_NAME=260318099.0.5\nOTHER=1\n'),
			'260318099.0.5',
		)
	})

	it("finds the sentry-cocoa that Sentry's podspec asks for", () => {
		assert.equal(
			sentryCocoaVersion("  other = '1.0.0'\n  sentry_cocoa_version = '9.30.1'\n"),
			'9.30.1',
		)
	})

	it('refuses a file that no longer says', () => {
		assert.throws(() => hermesVersion('OTHER=1\n'), /Hermes/u)
		assert.throws(() => sentryCocoaVersion('Pod::Spec.new\n'), /sentry-cocoa/u)
	})
})

describe('staleSwiftPackages', () => {
	let pin = (identity, revision, version) => ({identity, state: {revision, version}})
	let locked = (identity, revision, version) => ({
		packageRef: {identity},
		state: {checkoutState: {revision, version}},
		subpath: identity,
	})

	it('names only the packages whose commit moved', () => {
		let resolved = {
			pins: [pin('debugswift', 'new', '1.22.0'), pin('kickstartsdk', 'same', '0.6.0')],
		}
		let dependencies = [
			locked('kickstartsdk', 'same', '0.6.0'),
			locked('debugswift', 'old', '1.21.0'),
		]
		assert.deepEqual(staleSwiftPackages(resolved, dependencies), [
			{identity: 'debugswift', from: '1.21.0', revision: 'new', version: '1.22.0'},
		])
	})

	it('refuses a package added or removed, which needs a new lock file', () => {
		assert.throws(() => staleSwiftPackages({pins: [pin('added', 'a', '1.0.0')]}, []), /added/u)
		assert.throws(
			() => staleSwiftPackages({pins: []}, [locked('removed', 'a', '1.0.0')]),
			/removed/u,
		)
	})
})

describe('swiftPackageVersions', () => {
	let config = (...spmPackages) => ({products: [{name: 'ExpoFont'}, {spmPackages}]})

	it('reads the versions an Expo module builds with, by product', () => {
		let found = swiftPackageVersions(
			config(
				{productName: 'SDWebImage', version: {exact: '5.21.6'}},
				{productName: 'SDWebImageWebPCoder', version: {exact: '0.15.0'}},
			),
		)
		assert.deepEqual(found, {SDWebImage: '5.21.6', SDWebImageWebPCoder: '0.15.0'})
	})

	it('refuses a range, which names no one version', () => {
		assert.throws(
			() => swiftPackageVersions(config({productName: 'SDWebImage', version: {from: '5.0.0'}})),
			/SDWebImage/u,
		)
	})
})

describe('binaryTarget', () => {
	it('reads where a Swift package downloads its framework from', () => {
		let manifest = `
			.binaryTarget(
				name: "Other", url: "https://example.com/Other.zip", checksum: "aa"),
			.binaryTarget(
				name: "MapLibre",
				url: "https://example.com/MapLibre.zip",
				checksum: "de3a")`
		assert.deepEqual(binaryTarget(manifest, 'MapLibre'), {
			url: 'https://example.com/MapLibre.zip',
			checksum: 'de3a',
		})
		assert.throws(() => binaryTarget(manifest, 'Missing'), /Missing/u)
	})
})

describe('reportedHash', () => {
	it('reads the hash a build with a blank one reports', () => {
		let log = `error: hash mismatch in fixed-output derivation '/nix/store/x.drv':
         likely URL: https://example.com/x
          specified: sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
             got:    sha256-LWXtvVKY362GufR+FJ3DdWDsZVWVJ4su/ujZ5kCxALc=
`
		assert.equal(reportedHash(log), 'sha256-LWXtvVKY362GufR+FJ3DdWDsZVWVJ4su/ujZ5kCxALc=')
	})

	it('takes nothing from a build that failed for another reason, or reported two', () => {
		assert.throws(() => reportedHash('error: unable to download: HTTP error 404\n'), /404/u)
		assert.throws(() => reportedHash('got: sha256-a=\ngot: sha256-b=\n'), /two/u)
	})
})

describe('isPinned', () => {
	let pin = {version: '0.88.2', hash: 'sha256-LWXt'}

	it('accepts the version asked for', () => {
		assert.equal(isPinned(pin, {version: '0.88.2'}), true)
	})

	it('refuses another version', () => {
		assert.equal(isPinned(pin, {version: '0.89.0'}), false)
	})

	it('refuses the blank hash an interrupted run leaves behind', () => {
		assert.equal(isPinned({...pin, hash: ''}, {version: '0.88.2'}), false)
	})
})
