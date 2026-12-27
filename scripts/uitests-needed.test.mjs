import assert from 'node:assert/strict'
import {describe, it} from 'node:test'

import {uitestsNeeded} from './uitests-needed.mjs'

describe('uitestsNeeded', () => {
	it('skips a documentation-only change', () => {
		assert.equal(uitestsNeeded(['README.md', 'docs/notes.md']), false)
	})

	it('skips a Jest-only change', () => {
		assert.equal(
			uitestsNeeded([
				'modules/ccc-calendar/__tests__/query-select.test.ts',
				'source/testing/render.tsx',
			]),
			false,
		)
	})

	it('runs when any app code changed', () => {
		assert.equal(uitestsNeeded(['README.md', 'app/dictionary/index.tsx']), true)
	})

	it('runs when a dependency changed', () => {
		assert.equal(uitestsNeeded(['pnpm-lock.yaml']), true)
	})

	it('skips data the app fetches from the server', () => {
		assert.equal(
			uitestsNeeded(['data/breaks.yaml', 'data/building-hours/1-1-cage.yaml', 'data/privacy.md']),
			false,
		)
	})

	it('skips a data/_schemas/ file, which only the validation scripts read', () => {
		assert.equal(uitestsNeeded(['data/_schemas/faq.json']), false)
	})

	it('runs for data/sources.yaml, which the app ships a copy of', () => {
		assert.equal(uitestsNeeded(['data/breaks.yaml', 'data/sources.yaml']), true)
	})

	it('runs for a data/ file it does not know, despite its extension', () => {
		assert.equal(uitestsNeeded(['data/new-data-set.md']), true)
		assert.equal(uitestsNeeded(['data/new-data-set/one.yaml']), true)
	})

	it('skips the Mac apps, the radio transcriber and the data editor scripts', () => {
		assert.equal(
			uitestsNeeded([
				'macos/DataEditor/project.yml',
				'scripts/radio/pyproject.toml',
				'scripts/data-editor-pipeline.ts',
				'scripts/data-editor-jsc/entry.mjs',
				'scripts/build-data-editor-helper.mjs',
			]),
			false,
		)
	})

	it('skips what only the Android app builds from', () => {
		assert.equal(
			uitestsNeeded([
				'modules/selectable-text/android/build.gradle',
				'assets/android/notification-icon.png',
				'source/features/carleton/convocation-tabs.android.tsx',
				'modules/colors/platform.android.ts',
			]),
			false,
		)
	})

	it('skips the locks of mise’s npm tools, but runs for mise.lock, which holds their digests', () => {
		let locks = '.mise/locks/npm-changesets-cli/3.2.0'
		assert.equal(uitestsNeeded([`${locks}/aube-lock.yaml`, `${locks}/package.json`]), false)
		assert.equal(uitestsNeeded([`${locks}/aube-lock.yaml`, 'mise.lock']), true)
	})

	it('runs for source/android-ui/, whose symbols shared screens import', () => {
		assert.equal(uitestsNeeded(['source/android-ui/symbol-table.ts']), true)
	})

	it('runs for the script that writes the copy of data/ the app ships', () => {
		assert.equal(uitestsNeeded(['scripts/build-sources.mjs']), true)
	})

	it('runs when a native dependency pin changed', () => {
		// Package.resolved is ios_scripts/'s SwiftPM equivalent of
		// pnpm-lock.yaml, and ios.yml diffs it against a fresh resolve to
		// catch a stale pin -- exactly the case above, one directory over.
		assert.equal(uitestsNeeded(['ios_scripts/Package.resolved']), true)
	})

	it('skips an unrelated workflow but runs for the iOS one', () => {
		assert.equal(uitestsNeeded(['.github/workflows/check.yml']), false)
		assert.equal(uitestsNeeded(['.github/workflows/ios.yml']), true)
	})

	it('skips a node:test file, which sits beside its subject rather than in __tests__/', () => {
		assert.equal(uitestsNeeded(['scripts/split-uitests.test.mjs']), false)
		assert.equal(uitestsNeeded(['plugins/with-binary-stripping.test.ts']), false)
	})

	it('runs when the script under one of those tests changed', () => {
		assert.equal(uitestsNeeded(['scripts/split-uitests.mjs']), true)
	})

	it('runs when the UITests themselves changed', () => {
		assert.equal(uitestsNeeded(['uitests/ModuleHomeTests.swift']), true)
	})

	it('runs when a UITest in a subfolder changed', () => {
		assert.equal(uitestsNeeded(['uitests/Chaos/ChaosOracle.swift']), true)
	})

	it('runs when a campus recording changed, which the smoke tests read', () => {
		assert.equal(
			uitestsNeeded(['source/features/campus/__fixtures__/edu.carleton/GET-contacts.json']),
			true,
		)
	})

	it('runs on an empty list, which means we could not work out the diff', () => {
		assert.equal(uitestsNeeded([]), true)
	})
})
