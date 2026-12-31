fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'bc-smartphone'
author 'BC Gaming'
description 'Custom BC Gaming smartphone replacement for QBCore'
version '1.2.0'

ui_page 'html/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

files {
    'html/index.html',
    'html/style.css',
    'html/app.js'
}

dependencies {
    'qb-core',
    'ox_lib',
    'oxmysql',
    'ox_inventory',
    'pma-voice'
}
