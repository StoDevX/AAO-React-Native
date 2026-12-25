import {describe, expect, it} from '@jest/globals'
import {firstScheduleNote, hasKnownStatus, schedulesWithContent} from '../schedule-summary'
import {NamedBuildingScheduleType} from '../../types'

const withHours: NamedBuildingScheduleType = {
	title: 'Hours',
	hours: [{days: ['Mo'], from: '8:00am', to: '5:00pm'}],
}
const noticeOnly: NamedBuildingScheduleType = {
	title: 'Hours',
	notes: 'Closed for renovation until spring.',
	hours: [],
}

const closure: NamedBuildingScheduleType = {title: 'Hours', isPhysicallyOpen: false, hours: []}

describe('hasKnownStatus', () => {
	it('is true when any set lists an hour', () => {
		expect(hasKnownStatus([withHours])).toBe(true)
	})

	it('is true when a later set lists an hour and an earlier one does not', () => {
		expect(hasKnownStatus([noticeOnly, withHours])).toBe(true)
	})

	it('is false when every set is empty', () => {
		expect(hasKnownStatus([noticeOnly])).toBe(false)
	})

	it('is false for a building with no schedule at all', () => {
		expect(hasKnownStatus([])).toBe(false)
	})

	it('is true for an explicit closure, with or without a note', () => {
		expect(hasKnownStatus([closure])).toBe(true)
		expect(hasKnownStatus([{...closure, notes: 'Closed for Winter Break'}])).toBe(true)
	})

	it('is true when every set is an explicit closure', () => {
		expect(hasKnownStatus([closure, {...closure, title: 'Kitchen'}])).toBe(true)
	})

	it('is true for a closure beside a set with hours', () => {
		expect(hasKnownStatus([closure, withHours])).toBe(true)
	})

	// The other set may be seeing people by appointment, so one closed set does
	// not close the venue.
	it('is false for a closure beside a set with only a note', () => {
		expect(hasKnownStatus([closure, noticeOnly])).toBe(false)
		expect(hasKnownStatus([noticeOnly, closure])).toBe(false)
	})
})

describe('schedulesWithContent', () => {
	it('keeps sets with hours, a note or an explicit closure, and drops the rest', () => {
		let bare: NamedBuildingScheduleType = {title: 'Hours', hours: []}
		expect(schedulesWithContent([withHours, bare, noticeOnly, closure])).toEqual([
			withHours,
			noticeOnly,
			closure,
		])
	})
})

describe('firstScheduleNote', () => {
	it('returns the note from the first set that carries one', () => {
		expect(firstScheduleNote([withHours, noticeOnly])).toBe('Closed for renovation until spring.')
	})

	it('returns undefined when no set carries a note', () => {
		expect(firstScheduleNote([withHours])).toBeUndefined()
	})

	it('returns undefined for a building with no schedule at all', () => {
		expect(firstScheduleNote([])).toBeUndefined()
	})
})
