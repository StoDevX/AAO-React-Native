/**
 * `package.json` and `pnpm-lock.yaml` with only the packages that the app needs,
 * so that a new version of a tool only its developers use, such as the linter,
 * does not make Nix build the app again. nix/ios/app-packages.nix runs this.
 */

import {mkdirSync, readFileSync, writeFileSync} from 'node:fs'
import path from 'node:path'

let readJson = (file) => JSON.parse(readFileSync(file, 'utf8'))

/** The entries of an object that `keep` accepts, by key. */
let pick = (object, keep) =>
	Object.fromEntries(Object.entries(object ?? {}).filter(([key]) => keep(key)))

/** A snapshot's key without the peers it was resolved with, as `packages` has it. */
let withoutPeers = (key) => key.replace(/\(.*$/u, '')

/** Both files, less each developer package that `tools` does not name. */
export function appPackages(manifest, lock, tools) {
	for (let tool of tools) {
		if (!manifest.devDependencies?.[tool]) {
			throw new Error(`package.json has no developer package ${tool}`)
		}
	}
	let isTool = (name) => tools.includes(name)
	let importers = {
		...lock.importers,
		'.': {
			...lock.importers['.'],
			devDependencies: pick(lock.importers['.'].devDependencies, isTool),
		},
	}

	let needed = new Set()
	let queue = []
	let need = (dependencies, by) => {
		for (let [name, version] of Object.entries(dependencies ?? {})) {
			if (version.startsWith('link:')) {
				continue
			}
			// An alias's version names the package it stands for.
			let key = [`${name}@${version}`, version].find((each) => each in lock.snapshots)
			if (!key) {
				throw new Error(`pnpm-lock.yaml has no ${name}@${version}, which ${by} needs`)
			}
			if (!needed.has(key)) {
				needed.add(key)
				queue.push(key)
			}
		}
	}

	for (let [folder, importer] of Object.entries(importers)) {
		for (let kind of ['dependencies', 'devDependencies', 'optionalDependencies']) {
			let versions = Object.entries(importer[kind] ?? {}).map(([name, {version}]) => [
				name,
				version,
			])
			need(Object.fromEntries(versions), folder)
		}
	}
	while (queue.length > 0) {
		let key = queue.pop()
		need(lock.snapshots[key].dependencies, key)
		need(lock.snapshots[key].optionalDependencies, key)
	}

	let packages = new Set([...needed].map(withoutPeers))
	return {
		manifest: {...manifest, devDependencies: pick(manifest.devDependencies, isTool)},
		lock: {
			...lock,
			importers,
			packages: pick(lock.packages, (key) => packages.has(key)),
			snapshots: pick(lock.snapshots, (key) => needed.has(key)),
		},
	}
}

if (import.meta.main) {
	let [manifestFile, lockFile, directory, ...tools] = process.argv.slice(2)
	let kept = appPackages(readJson(manifestFile), readJson(lockFile), tools)
	mkdirSync(directory, {recursive: true})
	let write = (file, value) =>
		writeFileSync(path.join(directory, file), `${JSON.stringify(value, null, 2)}\n`)
	write('package.json', kept.manifest)
	// JSON is YAML too, so pnpm reads this as it is.
	write('pnpm-lock.yaml', kept.lock)
}
