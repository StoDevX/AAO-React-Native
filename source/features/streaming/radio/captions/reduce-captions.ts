import type {CaptionEvent} from '@frogpond/radio-captions'

/** One settled caption, or a marker where captions stopped; its id is stable for list keys. */
export type CaptionLine = {
	id: number
	text: string
	/**
	 * Set on a marker, which has no text: where captions were off (`gap`) or
	 * where the station played music (`music`).
	 */
	marker?: 'gap' | 'music'
}

/** The captions on screen: settled lines plus the one still being spoken. */
export type CaptionsState = {
	/** Settled lines, oldest first. */
	lines: CaptionLine[]
	/** The line being spoken now, which the next update replaces. */
	live: string
	nextId: number
}

export const EMPTY_CAPTIONS: CaptionsState = {lines: [], live: '', nextId: 0}

/** How many settled lines are kept, so hours of listening hold a bounded amount of text. */
export const MAX_CAPTION_LINES = 100

type Action =
	| CaptionEvent
	/** A line that settled only after the music that interrupted it began. */
	| {kind: 'finalBeforeMusic'; text: string}
	| {kind: 'clearLive'}
	| {kind: 'reset'}
	| {kind: 'gap'}
	| {kind: 'music'}

/**
 * Applies a caption event. A final replaces the live line, and a blank one
 * still clears it, so a line that settled to nothing does not stay on screen.
 */
export function reduceCaptions(state: CaptionsState, action: Action): CaptionsState {
	switch (action.kind) {
		case 'volatile':
			return {...state, live: action.text}
		case 'final': {
			let text = action.text.trim()
			if (text === '') return {...state, live: ''}
			let lines = [...state.lines, {id: state.nextId, text}].slice(-MAX_CAPTION_LINES)
			return {lines, live: '', nextId: state.nextId + 1}
		}
		case 'finalBeforeMusic': {
			let last = state.lines.at(-1)
			// Without the music's marker the transcript had no line to mark when it began.
			let marked = last?.marker === 'music'
			let before = marked ? {...state, lines: state.lines.slice(0, -1)} : state
			let settled = reduceCaptions(before, {kind: 'final', text: action.text})
			if (settled.nextId === state.nextId) return {...state, live: ''}
			return marked && last
				? {...settled, lines: [...settled.lines, last].slice(-MAX_CAPTION_LINES)}
				: withMarker(settled, 'music')
		}
		case 'gap':
		case 'music':
			return withMarker(state, action.kind)
		case 'clearLive':
			return {...state, live: ''}
		case 'reset':
			return EMPTY_CAPTIONS
		default: {
			let _exhaustive: never = action
			throw new Error(`Unhandled caption action: ${JSON.stringify(_exhaustive)}`)
		}
	}
}

/**
 * Marks a stretch in the transcript. Nothing to mark in an empty transcript,
 * and one marker marks a stretch, whichever kind came first.
 */
function withMarker(state: CaptionsState, marker: 'gap' | 'music'): CaptionsState {
	if (state.lines.length === 0 || state.lines.at(-1)?.marker !== undefined) return state
	let lines = [...state.lines, {id: state.nextId, text: '', marker}].slice(-MAX_CAPTION_LINES)
	return {...state, lines, nextId: state.nextId + 1}
}
