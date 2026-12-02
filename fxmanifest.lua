fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-houserobbery'
author 'Vanta Core (based on qb-houserobbery by Kakarot)'
description 'House robberies for Vanta Core: pick a front door, go in and search the cupboards, all decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-houserobbery'

-- Lets resources that depend on qb-houserobbery run with this one instead.
provide 'qb-houserobbery'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}

-- No qb-minigames: lib/client.lua has the skill check. The interior itself comes from Config.InteriorResource.
client_scripts {
    'lib/client.lua',
    'client/main.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/house.css',
    'html/app.js',
}

dependency 'vanta-core'
