import * as React from 'react'
import {Platform} from 'react-native'
import {Button, Divider, Host, Image, Menu} from '@expo/ui/swift-ui'
import {accessibilityLabel, frame} from '@expo/ui/swift-ui/modifiers'
import {openUrl} from '@frogpond/open-url'

import {useIsDevMode} from '../../../../lib/use-is-dev-mode'
import {track} from '../../../telemetry/track'
import type {Station} from '../stations'
import {useRadioStore} from '../store'
import {palette} from './palette'
import {uiCase} from '../../../../lib/ui-case'

/**
 * Full Schedule, Notifications and Open Website, behind the title's ••• button;
 * in dev mode also the radio's dev settings, below a divider. Those are for
 * captions, which Android does not have.
 */
export function StationMenu({station}: {station: Station}): React.ReactNode {
	let openFullSchedule = useRadioStore((state) => state.openFullSchedule)
	let openReminders = useRadioStore((state) => state.openReminders)
	let openDevSettings = useRadioStore((state) => state.openDevSettings)
	let isDev = useIsDevMode()
	let offersDevSettings = isDev && Platform.OS !== 'android'
	return (
		<Host matchContents={true}>
			<Menu
				label={<Image color={palette.primary} systemName="ellipsis" />}
				modifiers={[
					accessibilityLabel(`More for ${station.stationName}`),
					frame({width: 44, height: 44}),
				]}
			>
				<Button
					label="See full schedule"
					onPress={() => {
						// Stacked over the sheet, as the website is: a screen opened
						// beneath the sheet could not be seen without closing it.
						track({
							name: 'radio.action',
							attributes: {action: 'full_schedule', station: station.id},
						})
						openFullSchedule()
					}}
					systemImage="calendar"
				/>
				<Button
					label="Notifications"
					onPress={() => {
						track({name: 'radio.action', attributes: {action: 'reminders', station: station.id}})
						openReminders()
					}}
					systemImage="bell"
				/>
				<Button
					label={uiCase('Open Website')}
					onPress={() => {
						track({name: 'radio.action', attributes: {action: 'website', station: station.id}})
						void openUrl(station.websiteUrl)
					}}
					systemImage="safari"
				/>
				{offersDevSettings ? <Divider /> : null}
				{offersDevSettings ? (
					<Button
						label="Dev Settings"
						onPress={openDevSettings}
						systemImage="slider.horizontal.3"
					/>
				) : null}
			</Menu>
		</Host>
	)
}
