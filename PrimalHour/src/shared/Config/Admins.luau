-- Who can open the admin panel (F4). Checked on the SERVER only, so editing this on a
-- client does nothing.
--   * The game's owner is always an admin (the user account that owns the experience, or,
--     if a group owns it, members at GroupMinRank or higher; 255 = group owner).
--   * Add extra trusted accounts by their numeric Roblox UserId (from their profile URL).
--   * In Roblox Studio every test player is an admin, so you can test freely.

return {
	UserIds = {
		-- 123456789, -- example: a friend you trust
	},
	GroupMinRank = 255,
}
