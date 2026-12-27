import {
	EMPTY_CAPTIONS,
	MAX_CAPTION_LINES,
	reduceCaptions,
	type CaptionsState,
} from '../reduce-captions'

describe('reduceCaptions', () => {
	test('a volatile update replaces the live line', () => {
		let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'volatile', text: 'good eve'})
		state = reduceCaptions(state, {kind: 'volatile', text: 'good evening'})
		expect(state.live).toBe('good evening')
		expect(state.lines).toEqual([])
	})

	test('a final update becomes a line and clears the live one', () => {
		let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'volatile', text: 'good evening'})
		state = reduceCaptions(state, {kind: 'final', text: 'Good evening.'})
		expect(state.lines.map((line) => line.text)).toEqual(['Good evening.'])
		expect(state.live).toBe('')
	})

	test('a blank final adds no line', () => {
		let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: '  '})
		expect(state.lines).toEqual([])
	})

	test('history is capped, and ids stay unique', () => {
		let state = EMPTY_CAPTIONS
		for (let index = 0; index < MAX_CAPTION_LINES + 5; index++) {
			state = reduceCaptions(state, {kind: 'final', text: `line ${index}`})
		}
		expect(state.lines).toHaveLength(MAX_CAPTION_LINES)
		expect(state.lines[0]?.text).toBe('line 5')
		expect(new Set(state.lines.map((line) => line.id)).size).toBe(MAX_CAPTION_LINES)
	})

	test('clearLive drops the in-progress line but keeps history', () => {
		let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'One.'})
		state = reduceCaptions(state, {kind: 'volatile', text: 'two'})
		state = reduceCaptions(state, {kind: 'clearLive'})
		expect(state.live).toBe('')
		expect(state.lines).toHaveLength(1)
	})

	test('reset forgets everything', () => {
		let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'One.'})
		expect(reduceCaptions(state, {kind: 'reset'})).toEqual(EMPTY_CAPTIONS)
	})

	test('exactly the maximum number of lines drops nothing', () => {
		let state = EMPTY_CAPTIONS
		for (let index = 0; index < MAX_CAPTION_LINES; index++) {
			state = reduceCaptions(state, {kind: 'final', text: `line ${index}`})
		}
		expect(state.lines).toHaveLength(MAX_CAPTION_LINES)
		expect(state.lines[0]?.text).toBe('line 0')
	})

	test('ids keep rising past the cap', () => {
		let state = EMPTY_CAPTIONS
		let finals = MAX_CAPTION_LINES + 5
		for (let index = 0; index < finals; index++) {
			state = reduceCaptions(state, {kind: 'final', text: `line ${index}`})
		}
		let ids = state.lines.map((line) => line.id)
		expect(ids).toEqual([...ids].sort((a, b) => a - b))
		expect(ids.at(-1)).toBe(finals - 1)
	})

	test('a final after clearLive becomes a line', () => {
		let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'volatile', text: 'one'})
		state = reduceCaptions(state, {kind: 'clearLive'})
		state = reduceCaptions(state, {kind: 'final', text: 'One.'})
		expect(state.lines.map((line) => line.text)).toEqual(['One.'])
	})

	test('does not change the state it is given', () => {
		let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'One.'})
		let frozen = Object.freeze({
			...state,
			lines: Object.freeze(state.lines.map((line) => Object.freeze(line))) as typeof state.lines,
		})
		for (let action of [
			{kind: 'volatile', text: 'two'},
			{kind: 'final', text: 'Two.'},
			{kind: 'clearLive'},
			{kind: 'reset'},
		] as const) {
			expect(() => reduceCaptions(frozen, action)).not.toThrow()
		}
	})

	describe('gap', () => {
		test('marks nothing in an empty transcript', () => {
			expect(reduceCaptions(EMPTY_CAPTIONS, {kind: 'gap'})).toEqual(EMPTY_CAPTIONS)
		})

		test('appends one marker after lines, with an id of its own', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'Good evening.'})
			state = reduceCaptions(state, {kind: 'gap'})

			expect(state.lines.map((line) => line.marker === 'gap')).toEqual([false, true])
			expect(state.nextId).toBe(2)
		})

		test('is not doubled when the last line is already a marker', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'Good evening.'})
			state = reduceCaptions(state, {kind: 'gap'})
			state = reduceCaptions(state, {kind: 'gap'})

			expect(state.lines).toHaveLength(2)
		})

		test('counts toward the cap, which drops the oldest line first', () => {
			let state = EMPTY_CAPTIONS
			for (let index = 0; index < MAX_CAPTION_LINES; index++) {
				state = reduceCaptions(state, {kind: 'final', text: `line ${index}`})
			}
			state = reduceCaptions(state, {kind: 'gap'})

			expect(state.lines).toHaveLength(MAX_CAPTION_LINES)
			expect(state.lines[0]?.text).toBe('line 1')
			expect(state.lines.at(-1)?.marker).toBe('gap')
		})
	})

	describe('music', () => {
		test('marks nothing before anything was said', () => {
			expect(reduceCaptions(EMPTY_CAPTIONS, {kind: 'music'})).toEqual(EMPTY_CAPTIONS)
		})

		test('appends one music marker after lines, however often music is heard', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'Good evening.'})
			state = reduceCaptions(state, {kind: 'music'})
			state = reduceCaptions(state, {kind: 'music'})

			expect(state.lines.map((line) => line.marker ?? null)).toEqual([null, 'music'])
			expect(state.lines.at(-1)?.text).toBe('')
		})

		test('shares a marker with a gap: whichever came first stays, and nothing is doubled', () => {
			let said = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'Good evening.'})

			let musicThenGap = reduceCaptions(reduceCaptions(said, {kind: 'music'}), {kind: 'gap'})
			let gapThenMusic = reduceCaptions(reduceCaptions(said, {kind: 'gap'}), {kind: 'music'})

			expect(musicThenGap.lines.map((line) => line.marker ?? null)).toEqual([null, 'music'])
			expect(gapThenMusic.lines.map((line) => line.marker ?? null)).toEqual([null, 'gap'])
		})

		test('marks again once something is said after it', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'One.'})
			state = reduceCaptions(state, {kind: 'music'})
			state = reduceCaptions(state, {kind: 'final', text: 'Two.'})
			state = reduceCaptions(state, {kind: 'music'})

			expect(state.lines.map((line) => line.marker ?? null)).toEqual([null, 'music', null, 'music'])
		})
	})

	describe('finalBeforeMusic', () => {
		let shown = (state: CaptionsState) => state.lines.map((line) => line.marker ?? line.text)

		test('goes above the marker of the music that interrupted it', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'One.'})
			state = reduceCaptions(state, {kind: 'music'})
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: 'Two.'})
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: 'Three.'})

			expect(shown(state)).toEqual(['One.', 'Two.', 'Three.', 'music'])
			expect(new Set(state.lines.map((line) => line.id)).size).toBe(4)
		})

		test('brings the marker with it when it is the first thing said', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'music'})
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: 'One.'})

			expect(shown(state)).toEqual(['One.', 'music'])
		})

		test('goes below a gap, which it was said after', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'One.'})
			state = reduceCaptions(state, {kind: 'gap'})
			state = reduceCaptions(state, {kind: 'music'})
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: 'Two.'})

			expect(shown(state)).toEqual(['One.', 'gap', 'Two.', 'music'])
		})

		test('leaves the marker of an earlier song where it was', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'final', text: 'One.'})
			state = reduceCaptions(state, {kind: 'music'})
			// Speech between two songs, still unsettled when the second begins.
			state = reduceCaptions(state, {kind: 'music'})
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: 'Two.'})
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: 'Three.'})

			expect(shown(state)).toEqual(['One.', 'music', 'Two.', 'Three.', 'music'])
		})

		test('adds nothing when blank, but clears the live line', () => {
			let state = reduceCaptions(EMPTY_CAPTIONS, {kind: 'volatile', text: 'one'})
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: ' '})

			expect(state.lines).toEqual([])
			expect(state.live).toBe('')
		})

		test('keeps to the cap', () => {
			let state = EMPTY_CAPTIONS
			for (let index = 0; index < MAX_CAPTION_LINES; index++) {
				state = reduceCaptions(state, {kind: 'final', text: `line ${index}`})
			}
			state = reduceCaptions(state, {kind: 'finalBeforeMusic', text: 'Last.'})

			expect(state.lines).toHaveLength(MAX_CAPTION_LINES)
			expect(shown(state).slice(-2)).toEqual(['Last.', 'music'])
		})
	})
})
