--!strict
-- The notice board (decision 0150): the letter in the corner of the HUD. A notice is a few short pages the
-- game's makers wrote; the first is the welcome a new player reads after the intro. Pure data and rules, no
-- Roblox APIs. The save only records which ids were read (`Profile.notices`).

local StationConfig = require("./StationConfig")

local StationNotices = {}

-- `art`: "letter" (the letter's own picture) or "guardian" (the beta reward's portrait); none shows no picture.
export type Page = { title: string, text: string, art: string? }
-- `sub`: the line under the title in the list. An id is 16 characters or fewer (StationProgress keeps no longer).
export type Notice = { id: string, title: string, sub: string, pages: { Page } }

-- Newest first. Add a notice at the top; never reuse or rename an id (a save remembers it as read).
-- A page names only what the game has (QA sweep, REL-10): the Beta Shop while its product is on sale, and the
-- group once it has a name to give (a spec looks for both).
-- The welcome, during the beta or after it. It follows `StationConfig.BETA_GIFT`: ending the beta there is the one
-- change (QA sweep, REL-18). A save that read the beta's letter does not get this one again (the id is the same).
function StationNotices.welcome(beta: boolean): Notice
	local pages: { Page } = {
		{
			title = "Welcome to Jungle Rumble!",
			text = "Hatch animals, train them at your ranch and take them through the Wave Portal to battle the Shadow Legion, alone or with friends.",
			art = "letter",
		},
	}
	if beta then
		table.insert(pages, {
			title = "You are in the beta",
			text = "The game is still being built, so things will change and may break.\n\nBeta players get rewards nobody else can.",
		})
		table.insert(pages, {
			title = "Your beta reward",
			text = "The Sahara Guardian. Finish this month's gifts to get it. It is gone when the beta ends.",
			art = "guardian",
		})
	end
	return {
		id = "welcome",
		title = "Welcome to Jungle Rumble!",
		sub = if beta then "Start here: the beta and its reward" else "Start here",
		pages = pages,
	}
end

StationNotices.LIST = { StationNotices.welcome(StationConfig.BETA_GIFT ~= nil) } :: { Notice }

function StationNotices.find(id: string): Notice?
	for _, n in StationNotices.LIST do
		if n.id == id then
			return n
		end
	end
	return nil
end

-- Every notice id: what the server accepts as read.
function StationNotices.ids(): { string }
	local ids = {}
	for _, n in StationNotices.LIST do
		table.insert(ids, n.id)
	end
	return ids
end

-- The notices not in `read` (a save's `notices`), newest first.
function StationNotices.unread(read: { string }): { Notice }
	local out = {}
	for _, n in StationNotices.LIST do
		if table.find(read, n.id) == nil then
			table.insert(out, n)
		end
	end
	return out
end

return StationNotices
