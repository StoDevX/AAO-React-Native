import moment from 'moment-timezone'

import parity from '../../../../modules/campus-answers/__fixtures__/hours-parity.json'
import {contextualStatus} from '../../building-hours/lib'
import {withBreakInEffect} from '../../building-hours/lib/break-in-effect'
import type {BuildingType} from '../../building-hours/types'

/**
 * Siri answers from Swift, with no JavaScript running, so the rules for
 * whether a place is open are written twice. Both sides read this fixture:
 * HoursParityTests.swift asks Swift the same questions. A change to these
 * rules fails here first; update the fixture, then PlaceHours.swift until its
 * tests agree.
 */
describe('hours Siri must agree with', () => {
	let {timezone, breaks, places, cases} = parity

	it.each(cases)('$place at $at: $status', ({place, at, status}) => {
		let now = moment.tz(at, 'YYYY-MM-DD HH:mm', timezone)
		let inEffect = withBreakInEffect(
			places as BuildingType<unknown>[],
			{data: {timezone, breaks}},
			now.valueOf(),
		) as BuildingType[]
		let building = inEffect.find((candidate) => candidate.name === place) as BuildingType

		expect(contextualStatus(building, now, 'en-US').long).toBe(status)
	})
})
