import type {RadioLogo} from './theme'

/** A station's id in the sources manifest, which names its streams and schedule. */
export type StationId = 'ksto' | 'krlx' | 'kmnk'

/**
 * Everything the app knows about a radio station's screen. Where its audio
 * comes from is in `data/sources.yaml`, unless it plays a `recording`; see
 * `useStationSources`.
 */
export type Station = {
	id: StationId
	/** The station's logos. With more than one, tapping the logo shows the next. */
	logos: [RadioLogo, ...RadioLogo[]]
	/** The station's own home page, which the ••• menu's Open Website opens. */
	websiteUrl: string
	stationNumber: string
	title: string
	/** The id of the station's entry in its campus's `schedules`, which names its calendar. */
	schedule: string
	/** The station's listener chat, where it has one. */
	chatUrl?: string
	stationName: string
	/**
	 * Whether the sheet can caption the station. The caption decoder reads a
	 * progressive stream (KRLX's MP3), but AVFoundation exposes no audio from a
	 * streamed HLS asset (KSTO's; probed 2026-10-14 on macOS 27 and the iOS 27
	 * simulator), so captioning that would need our own HLS fetch and demux.
	 */
	captionsSupported: boolean
	/**
	 * A sound in the app that the station plays over and over in place of a
	 * stream, for a made-up station with nothing on the air.
	 */
	recording?: number
}

/**
 * A campus's own radio stations. The player offers every campus's stations
 * on every campus, since anyone can listen to any of them.
 */
export type RadioSection = {
	stations: ReadonlyArray<Station>
}
