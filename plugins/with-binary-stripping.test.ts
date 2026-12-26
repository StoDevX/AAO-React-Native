import assert from 'node:assert/strict'
import {join} from 'node:path'
import {describe, it} from 'node:test'

import xcode from 'xcode'
import type {XcodeProject} from 'xcode'

import {applyStripping} from './with-binary-stripping.ts'

function loadProject(): XcodeProject {
	let project = xcode.project(join(import.meta.dirname, 'fixtures/project.pbxproj'))
	project.parseSync()
	return project
}

function settingsFor(project: XcodeProject, target: string) {
	let key = project.findTargetKey(target) as string
	let native = project.pbxNativeTargetSection()[key]
	if (typeof native === 'string') throw new TypeError('no target')
	let list = project.pbxXCConfigurationList()[native.buildConfigurationList]
	if (typeof list === 'string') throw new TypeError('no configuration list')
	let section = project.pbxXCBuildConfigurationSection()
	return list.buildConfigurations.map((entry) => {
		let configuration = section[entry.value]
		if (typeof configuration === 'string') throw new TypeError('no configuration')
		return configuration.buildSettings as Record<string, string>
	})
}

describe('applyStripping', () => {
	it('strips in every build configuration of the app target', () => {
		let project = applyStripping(loadProject(), 'AllAboutAnything')
		let configurations = settingsFor(project, 'AllAboutAnything')
		assert.ok(configurations.length > 0)
		for (let settings of configurations) {
			assert.equal(settings.DEPLOYMENT_POSTPROCESSING, 'YES')
			assert.equal(settings.STRIPFLAGS, '"-rSTx"')
		}
	})

	it('leaves unrelated settings alone', () => {
		let before = settingsFor(loadProject(), 'AllAboutAnything')[0].PRODUCT_NAME
		let project = applyStripping(loadProject(), 'AllAboutAnything')
		assert.equal(settingsFor(project, 'AllAboutAnything')[0].PRODUCT_NAME, before)
	})

	it('is idempotent', () => {
		let once = applyStripping(loadProject(), 'AllAboutAnything').writeSync()
		let twice = applyStripping(
			applyStripping(loadProject(), 'AllAboutAnything'),
			'AllAboutAnything',
		).writeSync()
		assert.equal(twice, once)
	})

	it('throws when the target is missing', () => {
		assert.throws(() => applyStripping(loadProject(), 'NoSuchTarget'), /NoSuchTarget/u)
	})
})
