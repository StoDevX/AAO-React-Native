import AsyncStorage from '@react-native-async-storage/async-storage'
import {beforeEach, describe, expect, test} from '@jest/globals'

import {useRadioStore} from '../store'

describe('hydration', () => {
	beforeEach(async () => {
		await AsyncStorage.clear()
		useRadioStore.setState({showOnHome: true, hydrated: false})
	})

	test('is done once the saved switch has loaded', async () => {
		await AsyncStorage.setItem(
			'radio-preferences',
			JSON.stringify({state: {showOnHome: false}, version: 1}),
		)

		await useRadioStore.persist.rehydrate()

		expect(useRadioStore.getState()).toMatchObject({hydrated: true, showOnHome: false})
	})

	test('brings back the station last viewed', async () => {
		await AsyncStorage.setItem(
			'radio-preferences',
			JSON.stringify({state: {viewedStationId: 'krlx'}, version: 1}),
		)

		await useRadioStore.persist.rehydrate()

		expect(useRadioStore.getState().viewedStationId).toBe('krlx')
	})

	test('leaves captions off when the saved preferences predate them', async () => {
		useRadioStore.setState(useRadioStore.getInitialState(), true)
		await AsyncStorage.setItem(
			'radio-preferences',
			JSON.stringify({
				state: {showOnHome: true, logoIndexes: {}, viewedStationId: 'krlx'},
				version: 1,
			}),
		)

		await useRadioStore.persist.rehydrate()

		expect(useRadioStore.getState().captionsOn).toBe(false)
	})

	test('drops a followed show on a station the app no longer has', async () => {
		await AsyncStorage.setItem(
			'radio-preferences',
			JSON.stringify({
				state: {
					followedShows: [
						{stationId: 'ksto', title: 'Cafecito Hour'},
						{stationId: 'wmbr', title: 'Breakfast of Champions'},
					],
				},
				version: 1,
			}),
		)

		await useRadioStore.persist.rehydrate()

		expect(useRadioStore.getState().followedShows).toStrictEqual([
			{stationId: 'ksto', title: 'Cafecito Hour'},
		])
	})

	test('is done when the saved switch is corrupt, keeping the default', async () => {
		await AsyncStorage.setItem('radio-preferences', '{not json')

		await useRadioStore.persist.rehydrate()

		expect(useRadioStore.getState()).toMatchObject({hydrated: true, showOnHome: true})
	})
})
