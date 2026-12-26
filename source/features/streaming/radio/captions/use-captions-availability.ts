import type {Station} from '../stations'
import {useRadioStore, useStationPlayback} from '../store'
import {captionsAvailability, type CaptionsAvailability} from './captions-panel'
import {useCaptionsSwitch} from './captions-switch'

/**
 * Whether `station`, the one the sheet shows, can be captioned now; see
 * `captionsAvailability`. Apart from `useCaptions` so that Android, which shares
 * the player's buttons, does not load the captions module it does not have.
 */
export function useCaptionsAvailability(station: Station): CaptionsAvailability {
	let {playState} = useStationPlayback(station.id)
	let viewedIsPlaying = useRadioStore((state) => state.stationId === station.id)
	let switchedOn = useCaptionsSwitch()
	return switchedOn ? captionsAvailability({station, viewedIsPlaying, playState}) : 'off'
}
