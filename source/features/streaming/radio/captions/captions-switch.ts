import {z} from 'zod'

import {
	followsFeatureSwitches,
	useFeatureSwitches,
	type FeatureSwitches,
} from '../../../../lib/feature-switches'

const CaptionsSectionSchema = z.object({enabled: z.boolean()})

/**
 * Whether the published `data/features.yaml` turns captions on. Off until it
 * says so: while it has not loaded, and for a missing or malformed `captions`
 * section.
 */
export function captionsSwitchFrom(switches: FeatureSwitches | undefined): boolean {
	let parsed = CaptionsSectionSchema.safeParse(switches?.captions)
	return parsed.success && parsed.data.enabled
}

/** Whether captions are switched on; always so in a build that ignores the switches. */
export function useCaptionsSwitch(): boolean {
	let switches = useFeatureSwitches()
	return !followsFeatureSwitches() || captionsSwitchFrom(switches)
}
