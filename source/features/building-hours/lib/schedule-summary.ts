import type {NamedBuildingScheduleType} from '../types'

/**
 * Whether a set says outright that its doors are shut, by listing no hours and
 * `isPhysicallyOpen: false`. A set with hours can carry that flag too, for a
 * service with no door to walk through, such as a phone line.
 */
export function isExplicitClosure(set: NamedBuildingScheduleType): boolean {
	return set.isPhysicallyOpen === false && set.hours.length === 0
}

/**
 * Whether a building's schedule supports a status line: a set lists hours, or
 * every set is an explicit closure.
 *
 * Any other building is not closed -- it is unscheduled, and a status line
 * reading "Closed" would be a claim the data does not support. The row shows
 * the schedule's note instead. One closed set beside a set with only a note,
 * such as "By appointment", leaves the building unscheduled.
 */
export function hasKnownStatus(schedules: NamedBuildingScheduleType[]): boolean {
	return (
		schedules.some((set) => set.hours.length > 0) ||
		(schedules.length > 0 && schedules.every(isExplicitClosure))
	)
}

/** The schedule sets with an hour, a note or a closure to show; the rest draw nothing. */
export function schedulesWithContent(
	schedules: NamedBuildingScheduleType[],
): NamedBuildingScheduleType[] {
	return schedules.filter((set) => set.hours.length > 0 || set.notes || isExplicitClosure(set))
}

/** The note from the first schedule set that carries one, if any does. */
export function firstScheduleNote(schedules: NamedBuildingScheduleType[]): string | undefined {
	return schedules.find((set) => set.notes)?.notes
}
