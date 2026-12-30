import assert from 'node:assert/strict'
import {describe, it} from 'node:test'

import {requestedXcode, withXcode} from './xcode-versions.mjs'

describe('requestedXcode', () => {
	it('takes a version to download', () => {
		assert.deepEqual(requestedXcode('27.3'), {version: '27.3', file: 'Xcode_27.3.xip'})
	})

	it('takes an archive already here, and its version from its name', () => {
		assert.deepEqual(requestedXcode('/downloads/Xcode_27.2.xip'), {
			version: '27.2',
			file: 'Xcode_27.2.xip',
			path: '/downloads/Xcode_27.2.xip',
		})
	})

	it('refuses the format that x86sim cannot unpack', () => {
		assert.throws(() => requestedXcode('/downloads/Xcode_28.aea'), /\.aea/u)
	})

	it('refuses anything else', () => {
		assert.throws(() => requestedXcode(undefined), /27\.3/u)
		assert.throws(() => requestedXcode('latest'), /latest/u)
		assert.throws(() => requestedXcode('/downloads/renamed.xip'), /renamed\.xip/u)
		assert.throws(() => requestedXcode('/downloads/Backup_Xcode_27.3.xip'), /Backup_Xcode/u)
	})
})

describe('withXcode', () => {
	let xcodes = {
		default: '27.2',
		versions: {27.2: {file: 'Xcode_27.2.xip', hash: 'sha256-b='}},
	}

	it('adds a version without making it the default', () => {
		let entry = {file: 'Xcode_27.3.xip', hash: 'sha256-c='}
		assert.deepEqual(withXcode(xcodes, '27.3', entry), {
			default: '27.2',
			versions: {...xcodes.versions, 27.3: entry},
		})
	})

	it('refuses a different file for a version it has', () => {
		let same = {file: 'Xcode_27.2.xip', hash: 'sha256-b='}
		assert.deepEqual(withXcode(xcodes, '27.2', same), xcodes)
		assert.throws(() => withXcode(xcodes, '27.2', {...same, hash: 'sha256-x='}), /27\.2/u)
	})
})
