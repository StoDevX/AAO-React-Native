#!/usr/bin/env node

// Brings the versions and hashes that Nix needs into line with the app's own
// lockfiles, after a dependency moves:
//
//   nix/pins.json                what pnpm installs, and React Native's, Hermes'
//                                and Sentry's prebuilt frameworks, and the
//                                source of SDWebImage
//   nix/ios/locks/app.json       the app's Swift packages
//   nix/ios/pods/codegen/        React Native's code generator
//
// Nix downloads a file to learn its hash, so only what moved is downloaded.
// `--check` lists it instead, and exits 1 if there is any.
//
// The tools that build the app (Swift, x86sim, Xcode) do not follow a lockfile;
// their versions and hashes are changed by hand, in nix/ios.

import {spawnSync} from 'node:child_process'
import {readFileSync, writeFileSync} from 'node:fs'
import path from 'node:path'
import {load} from 'js-yaml'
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
import {REPO_ROOT} from './paths.mjs'

const PINS = 'nix/pins.json'
const SWIFT_LOCK = 'nix/ios/locks/app.json'
const CODEGEN = 'nix/ios/pods/codegen'

// What Nix calls each entry of `pnpm` and `downloads` in nix/pins.json
const PNPM_PACKAGES = {
	'all-about-olaf': 'ios.npm-packages',
	changeset: 'npm-tools.changeset.pnpmDeps',
	flakiness: 'npm-tools.flakiness.pnpmDeps',
	'source-map-explorer': 'npm-tools.source-map-explorer.pnpmDeps',
}
const DOWNLOADS = {
	'react-native': 'ios.pod-downloads.RCT_TESTONLY_RNCORE_TARBALL_PATH',
	'react-native-dependencies': 'ios.pod-downloads.RCT_USE_LOCAL_RN_DEP',
	hermes: 'ios.pod-downloads.HERMES_ENGINE_TARBALL_PATH',
	'sentry-cocoa': 'ios.pod-downloads.SENTRY_XCFRAMEWORK_CACHE_DIR',
	SDWebImage: 'ios.sd-web-image.sources.SDWebImage',
	SDWebImageWebPCoder: 'ios.sd-web-image.sources.SDWebImageWebPCoder',
}

let check = process.argv.includes('--check')

let read = (file) => readFileSync(path.join(REPO_ROOT, file), 'utf8')
let readJson = (file) => JSON.parse(read(file))
let writeJson = (file, value) =>
	writeFileSync(path.join(REPO_ROOT, file), `${JSON.stringify(value, null, 2)}\n`)

function run(command, args) {
	let {error, status, stdout, stderr} = spawnSync(command, args, {
		cwd: REPO_ROOT,
		encoding: 'utf8',
		maxBuffer: 2 ** 28,
	})
	if (error) {
		throw error
	}
	return {ok: status === 0, stdout, stderr}
}

function output(command, args) {
	let {ok, stdout, stderr} = run(command, args)
	if (!ok) {
		throw new Error(`${command} ${args.join(' ')} failed:\n${stderr}`)
	}
	return stdout.trim()
}

// Nix reads the files as they are on disk, but only those git knows of.
const FLAKE = `(builtins.getFlake "git+file://${REPO_ROOT}")`
const PACKAGES = `${FLAKE}.legacyPackages.x86_64-linux`
let expression = (code) => ['--impure', '--expr', code]

/** Builds something whose hash is blank, for the hash Nix then reports. */
function learnHash(code) {
	let {ok, stderr} = run('nix', ['build', '--no-link', ...expression(code)])
	if (ok) {
		throw new Error(`Nix accepted a blank hash for ${code}`)
	}
	return reportedHash(stderr)
}

/** The npm package at the version in pnpm-lock.yaml, installed here or not. */
let npmPackage = (name) =>
	output('nix', [
		'build',
		'--no-link',
		'--print-out-paths',
		...expression(`${PACKAGES}.ios.npm-package "${name}"`),
	])

let changes = []

/** Saves what `apply` changes, or puts the file back if it fails. */
function update(file, apply) {
	let before = read(file)
	try {
		let value = JSON.parse(before)
		apply(value, () => writeJson(file, value))
		writeJson(file, value)
	} catch (error) {
		writeFileSync(path.join(REPO_ROOT, file), before)
		throw error
	}
}

function updatePnpmPackages() {
	for (let [name, attribute] of Object.entries(PNPM_PACKAGES)) {
		// Named for its contents, so it moves when the lockfile does
		let source = path.basename(
			output('nix', ['eval', '--raw', ...expression(`"\${${PACKAGES}.${attribute}.src}"`)]),
		)
		if (isPinned(readJson(PINS).pnpm[name], {source})) {
			continue
		}
		changes.push(`${name}: its npm packages`)
		if (check) {
			continue
		}
		update(PINS, (pins, save) => {
			pins.pnpm[name] = {source, hash: ''}
			save()
			pins.pnpm[name].hash = learnHash(`${PACKAGES}.${attribute}`)
		})
	}
}

function updateDownloads(reactNative) {
	let reactNativeFiles = npmPackage('react-native')
	let hermes = hermesVersion(
		readFileSync(`${reactNativeFiles}/sdks/hermes-engine/version.properties`, 'utf8'),
	)
	let sentry = sentryCocoaVersion(
		readFileSync(`${npmPackage('@sentry/react-native')}/RNSentry.podspec`, 'utf8'),
	)
	let {SDWebImage, SDWebImageWebPCoder} = swiftPackageVersions(
		JSON.parse(readFileSync(`${npmPackage('expo-image-manipulator')}/spm.config.json`, 'utf8')),
	)
	let wanted = {
		'react-native': reactNative,
		'react-native-dependencies': reactNative,
		hermes,
		'sentry-cocoa': sentry,
		SDWebImage,
		SDWebImageWebPCoder,
	}

	for (let [name, version] of Object.entries(wanted)) {
		let pin = readJson(PINS).downloads[name]
		if (isPinned(pin, {version})) {
			continue
		}
		changes.push(`${name}: ${pin.version === version ? 'its hash' : `${pin.version} → ${version}`}`)
		if (check) {
			continue
		}
		update(PINS, (pins, save) => {
			pins.downloads[name] = {version, hash: ''}
			save()
			pins.downloads[name].hash = learnHash(`${PACKAGES}.${DOWNLOADS[name]}`)
		})
	}
}

function updateCodegen(reactNative) {
	let manifest = readJson(`${CODEGEN}/package.json`)
	// npm writes the lockfile after package.json has changed, so a run that was
	// cut short leaves the two apart.
	let locked = readJson(`${CODEGEN}/package-lock.json`).packages
	let {version: from} = locked['node_modules/@react-native/codegen']
	if (manifest.dependencies['@react-native/codegen'] === reactNative && from === reactNative) {
		return
	}
	changes.push(`@react-native/codegen: ${from} → ${reactNative}`)
	if (check) {
		return
	}
	update(`${CODEGEN}/package.json`, (value, save) => {
		value.dependencies['@react-native/codegen'] = reactNative
		save()
		output('npm', ['install', '--package-lock-only', '--ignore-scripts', '--prefix', CODEGEN])
	})
}

function updateSwiftPackages() {
	let stale = staleSwiftPackages(
		readJson('ios_scripts/Package.resolved'),
		readJson(SWIFT_LOCK).state.object.dependencies,
	)
	for (let {identity, from, revision, version} of stale) {
		changes.push(`${identity}: ${from} → ${version}`)
		if (check) {
			continue
		}
		update(SWIFT_LOCK, (lock) => {
			let {artifacts, dependencies} = lock.state.object
			let entry = dependencies.find(({packageRef}) => packageRef.identity === identity)
			let checkout = (hash) =>
				`${FLAKE}.inputs.nixpkgs.legacyPackages.x86_64-linux.fetchgit {
					url = "${entry.packageRef.location}"; rev = "${revision}"; hash = "${hash}";
				}`
			let hash = learnHash(checkout(''))
			lock.hashes[entry.subpath] = hash
			entry.state.checkoutState = {revision, version}

			for (let artifact of artifacts) {
				if (artifact.packageRef.identity === identity) {
					let files = output('nix', [
						'build',
						'--no-link',
						'--print-out-paths',
						...expression(checkout(hash)),
					])
					let manifest = readFileSync(`${files}/Package.swift`, 'utf8')
					Object.assign(artifact.source, binaryTarget(manifest, artifact.targetName))
				}
			}
		})
	}
}

let reactNative = installedVersion(load(read('pnpm-lock.yaml')), 'react-native')
updatePnpmPackages()
updateDownloads(reactNative)
updateCodegen(reactNative)
updateSwiftPackages()

if (changes.length === 0) {
	console.log("Nix's versions and hashes match the lockfiles.")
} else {
	console.log([check ? 'Out of date:' : 'Updated:', ...changes].join('\n  '))
	process.exitCode = check ? 1 : 0
}
