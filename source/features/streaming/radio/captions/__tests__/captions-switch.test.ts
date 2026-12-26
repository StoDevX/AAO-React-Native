import {describe, expect, test} from '@jest/globals'

import {captionsSwitchFrom} from '../captions-switch'

describe('captionsSwitchFrom', () => {
	test('follows the published switch', () => {
		expect(captionsSwitchFrom({captions: {enabled: true}})).toBe(true)
		expect(captionsSwitchFrom({captions: {enabled: false}})).toBe(false)
	})

	test('is off until the file has loaded, and for a file without captions', () => {
		expect(captionsSwitchFrom(undefined)).toBe(false)
		expect(captionsSwitchFrom({radio: {krlx: {enabled: true}}})).toBe(false)
	})

	test('is off for a switch that is not a boolean', () => {
		expect(captionsSwitchFrom({captions: {enabled: 'true'}})).toBe(false)
	})
})
