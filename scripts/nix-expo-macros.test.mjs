import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import {it} from 'node:test'

import {REPO_ROOT} from './paths.mjs'

let read = (file) => fs.readFileSync(path.join(REPO_ROOT, file), 'utf8')

it("builds the version of Expo's macros that the app installs", () => {
	let [, built] = read('nix/ios/expo-macros.nix').match(/^ {2}version = "(.+)";$/mu)
	let installed = [...read('pnpm-lock.yaml').matchAll(/^ {2}expo-modules-macros@([^:(]+)/gmu)]

	assert.deepEqual(
		[...new Set(installed.map(([, version]) => version))],
		[built],
		'update the version and hash in nix/ios/expo-macros.nix to match pnpm-lock.yaml',
	)
})
