import {beforeEach, describe, expect, test} from '@jest/globals'
import {act, renderHook} from '@testing-library/react-native'

import {useCampusStore} from '../../../campus/store'
import {radioControl, useIsReminding, useRadioStore, useStationPlayback} from '../store'

const ERROR = {code: 4, message: 'The stream could not be played.'}
const CAFECITO = {stationId: 'ksto', title: 'Cafecito Hour'} as const

function reset() {
	useRadioStore.setState({
		stationId: null,
		playState: 'stopped',
		error: null,
		playerKey: 0,
		viewedStationId: 'ksto',
		sheetOpen: false,
		showOnHome: true,
		captionsOn: false,
		logoIndexes: {},
		followedShows: [],
		reminderPermission: null,
	})
}

describe('playback', () => {
	beforeEach(reset)

	test('loads nothing until a station is played', () => {
		expect(useRadioStore.getState()).toMatchObject({stationId: null, playState: 'stopped'})
	})

	test('playing loads the station, waits for the player, and gives it a new key', () => {
		useRadioStore.getState().play('krlx')
		expect(useRadioStore.getState()).toMatchObject({
			stationId: 'krlx',
			playState: 'starting',
			playerKey: 1,
		})
	})

	test('playing the same station again mounts a fresh player', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportError(1, ERROR)
		useRadioStore.getState().play('krlx')
		expect(useRadioStore.getState()).toMatchObject({playerKey: 2, error: null})
	})

	test('stop unloads the station', () => {
		useRadioStore.getState().play('ksto')
		useRadioStore.getState().stop()
		expect(useRadioStore.getState()).toMatchObject({stationId: null, playState: 'stopped'})
	})

	test('the current player reporting playing marks it playing', () => {
		useRadioStore.getState().play('ksto')
		useRadioStore.getState().reportPlaying(1)
		expect(useRadioStore.getState().playState).toBe('playing')
	})

	test('the current player pausing on its own pauses the station and keeps it loaded', () => {
		useRadioStore.getState().play('ksto')
		useRadioStore.getState().reportPlaying(1)
		useRadioStore.getState().reportStopped(1)
		expect(useRadioStore.getState()).toMatchObject({stationId: 'ksto', playState: 'paused'})
	})

	test('pausing keeps the station loaded, to resume', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportPlaying(1)
		useRadioStore.getState().pause()
		expect(useRadioStore.getState()).toMatchObject({
			stationId: 'krlx',
			playState: 'paused',
			playerKey: 1,
		})
	})

	test('pausing with nothing loaded, or after a failure, does nothing', () => {
		useRadioStore.getState().pause()
		expect(useRadioStore.getState()).toMatchObject({stationId: null, playState: 'stopped'})

		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportError(1, ERROR)
		useRadioStore.getState().pause()
		expect(useRadioStore.getState()).toMatchObject({playState: 'stopped', error: ERROR})
	})

	test('playing a paused station mounts a fresh player, which starts the stream afresh', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportPlaying(1)
		useRadioStore.getState().pause()
		useRadioStore.getState().play('krlx')
		expect(useRadioStore.getState()).toMatchObject({playState: 'starting', playerKey: 2})
	})

	test('resuming a paused station starts it again in the same player', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().pause()
		useRadioStore.getState().resume()
		expect(useRadioStore.getState()).toMatchObject({
			stationId: 'krlx',
			playState: 'starting',
			playerKey: 1,
		})
	})

	test('resuming does nothing unless the station is paused', () => {
		useRadioStore.getState().resume()
		expect(useRadioStore.getState()).toMatchObject({stationId: null, playState: 'stopped'})

		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportPlaying(1)
		useRadioStore.getState().resume()
		expect(useRadioStore.getState().playState).toBe('playing')
	})

	test('a paused station stays paused when its player reports stopping again', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().pause()
		useRadioStore.getState().reportStopped(1)
		expect(useRadioStore.getState()).toMatchObject({stationId: 'krlx', playState: 'paused'})
	})

	test('a replaced player stopping does not unload the station that replaced it', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().play('ksto')
		useRadioStore.getState().reportStopped(1)
		expect(useRadioStore.getState()).toMatchObject({stationId: 'ksto', playState: 'starting'})
	})

	test('a replaced player cannot mark the new station playing or failed', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().play('ksto')
		useRadioStore.getState().reportPlaying(1)
		useRadioStore.getState().reportError(1, ERROR)
		expect(useRadioStore.getState()).toMatchObject({playState: 'starting', error: null})
	})

	test('the failed player pausing itself afterwards keeps the error on show', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportError(1, ERROR)
		useRadioStore.getState().reportStopped(1)
		expect(useRadioStore.getState()).toMatchObject({stationId: 'krlx', error: ERROR})
	})

	test('a stall while playing waits on the stream again', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportPlaying(1)
		useRadioStore.getState().reportWaiting(1)
		expect(useRadioStore.getState().playState).toBe('starting')
	})

	test('a stall from a replaced player changes nothing', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().play('ksto')
		useRadioStore.getState().reportPlaying(2)
		useRadioStore.getState().reportWaiting(1)
		expect(useRadioStore.getState().playState).toBe('playing')
	})

	test('an error stops the station but keeps it loaded, to retry', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().reportError(1, ERROR)
		expect(useRadioStore.getState()).toMatchObject({
			stationId: 'krlx',
			playState: 'stopped',
			error: ERROR,
		})
	})
})

describe('viewing', () => {
	beforeEach(reset)

	test('browsing changes the viewed station and never playback', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().browse('ksto')
		expect(useRadioStore.getState()).toMatchObject({
			viewedStationId: 'ksto',
			stationId: 'krlx',
			playState: 'starting',
		})
	})

	test('opening the sheet with no station named shows the loaded one', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().openSheet()
		expect(useRadioStore.getState()).toMatchObject({sheetOpen: true, viewedStationId: 'krlx'})
	})

	test('opening the sheet with nothing loaded shows the last station viewed', () => {
		useRadioStore.getState().browse('krlx')
		useRadioStore.getState().openSheet()
		expect(useRadioStore.getState()).toMatchObject({sheetOpen: true, viewedStationId: 'krlx'})
	})

	test("opening the sheet on a dev-only campus shows that campus's station, not another's", () => {
		useCampusStore.setState({campus: 'example.college'})
		useRadioStore.getState().openSheet()
		expect(useRadioStore.getState().viewedStationId).toBe('kmnk')
		useCampusStore.setState({campus: 'edu.stolaf'})
	})

	test("opening the sheet on a station this campus doesn't offer shows its first one", () => {
		useRadioStore.getState().browse('kmnk')
		useRadioStore.getState().openSheet()
		expect(useRadioStore.getState().viewedStationId).toBe('ksto')
	})

	test('opening the sheet on a named station shows that one', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().openSheet('ksto')
		expect(useRadioStore.getState().viewedStationId).toBe('ksto')
	})

	test('closing the sheet leaves playback alone', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().openSheet()
		useRadioStore.getState().closeSheet()
		expect(useRadioStore.getState()).toMatchObject({sheetOpen: false, stationId: 'krlx'})
	})
})

describe('devSettingsOpen', () => {
	beforeEach(reset)

	test('opens and closes the dev settings over the sheet, which stays open', () => {
		useRadioStore.getState().openSheet()
		useRadioStore.getState().openDevSettings()
		expect(useRadioStore.getState()).toMatchObject({devSettingsOpen: true, sheetOpen: true})

		useRadioStore.getState().closeDevSettings()
		expect(useRadioStore.getState()).toMatchObject({devSettingsOpen: false, sheetOpen: true})
	})

	test('closing the sheet closes them too', () => {
		useRadioStore.getState().openSheet()
		useRadioStore.getState().openDevSettings()

		useRadioStore.getState().closeSheet()

		expect(useRadioStore.getState().devSettingsOpen).toBe(false)
	})
})

describe('showOnHome', () => {
	beforeEach(reset)

	test('is on by default', () => {
		expect(useRadioStore.getState().showOnHome).toBe(true)
	})

	test('turning it off stops a loaded station', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().setShowOnHome(false)
		expect(useRadioStore.getState()).toMatchObject({showOnHome: false, stationId: null})
	})

	test('the logo each station shows, the station last viewed, the shows followed and whether Android was asked about on-time reminders are the only other state saved, not captions', () => {
		useRadioStore.getState().play('krlx')
		useRadioStore.getState().setCaptionsOn(true)
		useRadioStore.getState().setLogoIndex('ksto', 1)
		useRadioStore.getState().browse('krlx')
		useRadioStore.getState().follow(CAFECITO)
		let {partialize} = useRadioStore.persist.getOptions()
		expect(partialize?.(useRadioStore.getState())).toStrictEqual({
			showOnHome: true,
			logoIndexes: {ksto: 1},
			viewedStationId: 'krlx',
			followedShows: [CAFECITO],
			onTimeAsked: false,
		})
	})
})

describe('captionsOn', () => {
	test('is off in a fresh store', () => {
		expect(useRadioStore.getInitialState().captionsOn).toBe(false)
	})
})

describe('followed shows', () => {
	beforeEach(reset)

	test('following a show adds it once', () => {
		useRadioStore.getState().follow(CAFECITO)
		useRadioStore.getState().follow({...CAFECITO})
		expect(useRadioStore.getState().followedShows).toStrictEqual([CAFECITO])
	})

	test('the same title on another station is a different show', () => {
		useRadioStore.getState().follow({stationId: 'ksto', title: 'Static'})
		useRadioStore.getState().follow({stationId: 'krlx', title: 'Static'})
		expect(useRadioStore.getState().followedShows).toHaveLength(2)
	})

	test('a show restyled by its station is still the show followed', () => {
		useRadioStore.getState().follow({stationId: 'krlx', title: 'HOZ'})
		useRadioStore.getState().follow({stationId: 'krlx', title: 'hoz!'})
		expect(useRadioStore.getState().followedShows).toHaveLength(1)
		useRadioStore.getState().unfollow({stationId: 'krlx', title: 'Hoz'})
		expect(useRadioStore.getState().followedShows).toStrictEqual([])
	})

	test('unfollowing removes only that show', () => {
		useRadioStore.getState().follow(CAFECITO)
		useRadioStore.getState().follow({stationId: 'krlx', title: 'Cafecito Hour'})
		useRadioStore.getState().unfollow({...CAFECITO})
		expect(useRadioStore.getState().followedShows).toStrictEqual([
			{stationId: 'krlx', title: 'Cafecito Hour'},
		])
	})

	test('a followed show reminds only once notifications are allowed', async () => {
		let {result} = await renderHook(() => useIsReminding(CAFECITO))
		await act(() => useRadioStore.getState().follow(CAFECITO))
		expect(result.current).toBe(false)

		await act(() => useRadioStore.getState().setReminderPermission('denied'))
		expect(result.current).toBe(false)

		await act(() => useRadioStore.getState().setReminderPermission('granted'))
		expect(result.current).toBe(true)

		await act(() => useRadioStore.getState().unfollow(CAFECITO))
		expect(result.current).toBe(false)
	})
})

describe('useStationPlayback', () => {
	beforeEach(reset)

	test('shows the loaded station as it is', async () => {
		let {result} = await renderHook(() => useStationPlayback('krlx'))
		await act(() => {
			useRadioStore.getState().play('krlx')
			useRadioStore.getState().reportError(1, ERROR)
		})
		expect(result.current).toEqual({playState: 'stopped', error: ERROR})
	})

	test('shows any other station as stopped, without the loaded one’s error', async () => {
		let {result} = await renderHook(() => useStationPlayback('ksto'))
		await act(() => {
			useRadioStore.getState().play('krlx')
			useRadioStore.getState().reportError(1, ERROR)
		})
		expect(result.current).toEqual({playState: 'stopped', error: null})
	})
})

describe('radioControl', () => {
	test('offers Pause while a station starts or plays', () => {
		expect(radioControl('starting', null)).toBe('pause')
		expect(radioControl('playing', null)).toBe('pause')
	})

	test('offers Play to a station that is paused, or not loaded', () => {
		expect(radioControl('paused', null)).toBe('play')
		expect(radioControl('stopped', null)).toBe('play')
	})

	test('offers Stop to a station that failed, as the only way to unload it', () => {
		expect(radioControl('stopped', ERROR)).toBe('stop')
	})
})
