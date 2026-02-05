fx_version 'cerulean'
game 'gta5'

name 'botz_speedometer'
author 'Botz'
version '1.0.0'
description 'DUI-based speedometer HUD using ox_lib lib.dui'

shared_scripts {
	'@ox_lib/init.lua'
}

client_scripts {
	'config.lua',
	'client/client.lua'
}

files {
	'web/index.html',
	'web/style.css',
	'web/app.js',
	'web/assets/**'
}

lua54 'yes'