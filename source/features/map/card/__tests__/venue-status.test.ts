import moment from 'moment-timezone'
import {describe, expect, test} from '@jest/globals'

import {venueStatus} from '../venue-status'
import type {BuildingType} from '../../../building-hours/types'

const NOW = moment.tz('2026-09-07 14:00', 'America/Chicago') // Monday 2pm

function venueWith(schedule: BuildingType['schedule']): BuildingType {
	return {name: 'Bookstore', category: 'Shopping', schedule}
}

describe('venueStatus', () => {
	test('reads "Closed" for an explicit closure, with or without a note', () => {
		let closure = {title: 'Hours', isPhysicallyOpen: false, hours: []}
		let noted = {...closure, notes: 'Closed for Winter Break'}
		expect(venueStatus(venueWith([closure]), NOW)?.text).toBe('Closed')
		expect(venueStatus(venueWith([noted]), NOW)?.text).toBe('Closed')
	})

	test('gives none for a venue with only a note', () => {
		let venue = venueWith([{title: 'Hours', notes: 'By appointment.', hours: []}])
		expect(venueStatus(venue, NOW)).toBeUndefined()
	})
})
