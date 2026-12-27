import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {join} from 'node:path'
import {describe, it} from 'node:test'

import xcode from 'xcode'
import type {XcodeProject} from 'xcode'

import {addAppIntents, startCampusIndex, withSdkCondition} from './with-app-intents.ts'

const APP_TARGET = 'AllAboutAnything'
const OPTIONS = {files: ['First.swift', 'Second.swift'], projectPath: '../intents'}

const STOCK = readFileSync(join(import.meta.dirname, 'fixtures/AppDelegate.swift'), 'utf8')

function loadProject(): XcodeProject {
	let project = xcode.project(join(import.meta.dirname, 'fixtures/project.pbxproj'))
	project.parseSync()
	return project
}

/** The files the app target compiles, as Xcode names them. */
function compiled(project: XcodeProject): string[] {
	let phase = project.pbxSourcesBuildPhaseObj(project.findTargetKey(APP_TARGET) as string)
	assert.ok(phase, `${APP_TARGET} compiles nothing`)
	return phase.files.map((file) => file.comment ?? '')
}

describe('addAppIntents', () => {
	it('compiles each file into the app target', () => {
		let files = compiled(addAppIntents(loadProject(), APP_TARGET, OPTIONS))
		assert.ok(files.includes('First.swift in Sources'))
		assert.ok(files.includes('Second.swift in Sources'))
	})

	// Prebuild patches an existing ios/ in place.
	it('is idempotent', () => {
		let project = addAppIntents(loadProject(), APP_TARGET, OPTIONS)
		let once = project.writeSync()
		assert.equal(addAppIntents(project, APP_TARGET, OPTIONS).writeSync(), once)
	})

	it('writes no field without a value', () => {
		let written = addAppIntents(loadProject(), APP_TARGET, OPTIONS).writeSync()
		assert.ok(!written.includes('undefined'))
	})

	it('throws when the app target is missing', () => {
		assert.throws(() => addAppIntents(loadProject(), 'Missing', OPTIONS), /no `Missing` target/u)
	})
})

describe('withSdkCondition', () => {
	it('keeps the conditions already set, and adds its own once', () => {
		let once = withSdkCondition('"$(inherited) EXPO_CONFIGURATION_DEBUG"')
		assert.equal(once, '"$(inherited) EXPO_CONFIGURATION_DEBUG CAMPUS_SDK_$(SDK_VERSION_MINOR)"')
		assert.equal(withSdkCondition(once), once)
	})
})

describe('startCampusIndex', () => {
	// JavaScript can hand over a campus as soon as React Native starts.
	it('starts before React Native', () => {
		let result = startCampusIndex(STOCK)
		assert.ok(result.indexOf('CampusIndex.start()') < result.indexOf('ReactNativeDelegate()'))
		assert.ok(result.includes('CampusIndex.start()'))
	})

	it('is idempotent', () => {
		let once = startCampusIndex(STOCK)
		assert.equal(startCampusIndex(once), once)
	})

	it('throws when the launch anchor is missing', () => {
		assert.throws(
			() => startCampusIndex(STOCK.replace('let delegate = ReactNativeDelegate()', '')),
			/with-app-intents/u,
		)
	})
})
