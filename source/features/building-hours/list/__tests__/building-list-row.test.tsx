import React from 'react'
import moment from 'moment-timezone'
import {describe, expect, test} from '@jest/globals'
import {render} from '@testing-library/react-native'
import * as ReactNative from 'react-native'

import {BuildingListRow} from '../building-list-row'
import type {BuildingType} from '../../types'

const now = moment.tz('2026-09-07 14:00', 'America/Chicago') // Monday 2pm

const scheduled: BuildingType = {
	name: 'Tomson Hall',
	category: 'Academia',
	kind: 'building',
	schedule: [
		{title: 'Hours', hours: [{days: ['Mo', 'Tu', 'We', 'Th', 'Fr'], from: '8:00am', to: '5:00pm'}]},
	],
}

const noticeOnly: BuildingType = {
	name: 'The Cage',
	category: 'Dining',
	kind: 'building',
	schedule: [{title: 'Hours', notes: 'Closed for renovation.', hours: []}],
}

const almostOpen: BuildingType = {
	name: 'Buntrock Commons',
	category: 'Student Life',
	kind: 'building',
	schedule: [{title: 'Hours', hours: [{days: ['Mo'], from: '2:15pm', to: '5:00pm'}]}],
}

const almostClosed: BuildingType = {
	name: 'Rolvaag Memorial Library',
	category: 'Academia',
	kind: 'building',
	schedule: [{title: 'Hours', hours: [{days: ['Mo'], from: '8:00am', to: '2:15pm'}]}],
}

function renderRow(building: BuildingType, isFavorite = false) {
	return render(
		<BuildingListRow
			building={building}
			isFavorite={isFavorite}
			now={now}
			onSelect={jest.fn()}
			onToggleFavorite={jest.fn()}
		/>,
	)
}

afterEach(() => {
	jest.restoreAllMocks()
})

describe('what the row says on its status line', () => {
	test('gives the live status when the building has hours', async () => {
		let {queryByText} = await renderRow(scheduled)

		expect(queryByText('Open until 5 PM')).not.toBeNull()
	})

	test('falls back to the note when the building has no hours at all', async () => {
		// A building with an empty `hours` is unscheduled, not closed -- saying
		// "Closed" would claim something the data does not support.
		let {queryByText} = await renderRow(noticeOnly)

		expect(queryByText('Closed for renovation.')).not.toBeNull()
		expect(queryByText('Closed')).toBeNull()
	})

	test('says "Closed" for an explicit closure with no note', async () => {
		let {queryByText} = await renderRow({
			...noticeOnly,
			schedule: [{title: 'Hours', isPhysicallyOpen: false, hours: []}],
		})

		expect(queryByText('Closed')).not.toBeNull()
	})

	test('says "Closed" in place of the note for an explicit closure', async () => {
		let {queryByText} = await renderRow({
			...noticeOnly,
			schedule: [
				{title: 'Hours', isPhysicallyOpen: false, notes: 'Closed for Winter Break', hours: []},
			],
		})

		expect(queryByText('Closed')).not.toBeNull()
		expect(queryByText('Closed for Winter Break')).toBeNull()
	})

	test('says nothing rather than guessing when there are neither hours nor a note', async () => {
		let bare: BuildingType = {name: 'Nowhere', category: 'Other', kind: 'space', schedule: []}
		let {queryByText} = await renderRow(bare)

		expect(queryByText('Closed')).toBeNull()
	})
})

describe('the accessibility label', () => {
	test('reads the name and the status together', async () => {
		let {queryByLabelText} = await renderRow(scheduled)

		expect(queryByLabelText('Tomson Hall, Open until 5 PM')).not.toBeNull()
	})
})

describe('the status glyph', () => {
	test('keeps the dot-in-a-ring symbol in dark mode', async () => {
		jest.spyOn(ReactNative, 'useColorScheme').mockReturnValue('dark')

		let almostOpenRow = await renderRow(almostOpen)
		let almostClosedRow = await renderRow(almostClosed)

		expect(almostOpenRow.queryByTestId('symbol-record.circle')).not.toBeNull()
		expect(almostClosedRow.queryByTestId('symbol-record.circle')).not.toBeNull()
	})
})

describe('what the row says under the name', () => {
	// The formal name belongs on the detail sheet: a list of venues reads as a
	// list of the names people use, and "DiSCO" is one of those names.
	test('leaves a venue formal name to the detail sheet', async () => {
		let disco: BuildingType = {
			name: 'DiSCO',
			subtitle: 'Digital Scholarship Center at St. Olaf',
			category: 'Libraries',
			kind: 'building',
			schedule: [{title: 'Hours', hours: [{days: ['Mo'], from: '8:00am', to: '9:00pm'}]}],
		}

		let {queryByText} = await renderRow(disco)

		expect(queryByText('Digital Scholarship Center at St. Olaf')).toBeNull()
	})

	test('leaves an abbreviation to the detail sheet too', async () => {
		let asc: BuildingType = {
			name: 'Academic Success Center',
			abbreviation: 'ASC',
			category: 'Help and Support',
			kind: 'building',
			schedule: [{title: 'Hours', hours: [{days: ['Mo'], from: '8:00am', to: '5:00pm'}]}],
		}

		let {queryByText} = await renderRow(asc)

		expect(queryByText('(ASC)')).toBeNull()
	})
})
