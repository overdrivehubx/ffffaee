-- Path: ReplicatedStorage.GUI2.MainPC.Menu.Trade (Offline Debug Sandbox version)
-- ClassName: LocalScript
--
-- ЧТО ЭТО:
-- Полностью локальная (offline) версия Trade UI для отладки анимаций,
-- проверки верстки слотов и создания демо-материалов без сервера.
-- Все RemoteEvent:FireServer() / RemoteFunction:InvokeServer() убраны.
-- Вся сессия хранится в DebugTradeTable. Оригинальные функции отрисовки
-- (UpdateTrade / UpdateInventory) не тронуты — меняется только источник данных.

--============================================================
-- 1. БАЗЫ ДАННЫХ (пробуем взять реальные модули, иначе — заглушки)
--============================================================

local function TryRequire(instanceRef)
	if not instanceRef then return nil end
	local ok, result = pcall(require, instanceRef)
	if ok then return result end
	return nil
end

-- Если у тебя реальные ItemData/PetData/Rarity лежат как ModuleScript
-- где-то в ReplicatedStorage — впиши сюда путь, и они подхватятся сами.
local ItemData = TryRequire(game.ReplicatedStorage:FindFirstChild("ItemData")) or {
	["DefaultKnife"] = { ItemName = "Default Knife", Rarity = "Common", Image = "rbxassetid://0" },
	["DefaultGun"]   = { ItemName = "Default Gun",   Rarity = "Common", Image = "rbxassetid://0" },
	["ChromaKnife"]  = { ItemName = "Chroma Knife",  Rarity = "Legendary", Image = "rbxassetid://0", Chroma = true },
	["GodlyKnife"]   = { ItemName = "Godly Knife",   Rarity = "Godly", Image = "rbxassetid://0" },
	["AncientGun"]   = { ItemName = "Ancient Gun",   Rarity = "Ancient", Image = "rbxassetid://0" },
}

local PetData = TryRequire(game.ReplicatedStorage:FindFirstChild("PetData")) or {
	["Dog"]     = { Name = "Dog",     Rarity = "Uncommon",  Image = "rbxassetid://0" },
	["Dragon"]  = { Name = "Dragon",  Rarity = "Legendary", Image = "rbxassetid://0" },
	["Phoenix"] = { Name = "Phoenix", Rarity = "Godly",     Image = "rbxassetid://0", Chroma = true },
}

local Rarity = TryRequire(game.ReplicatedStorage:FindFirstChild("Rarity")) or {
	Classic   = Color3.fromRGB(200, 200, 200),
	Common    = Color3.fromRGB(190, 190, 190),
	Uncommon  = Color3.fromRGB(120, 200, 120),
	Rare      = Color3.fromRGB(80, 140, 255),
	Legendary = Color3.fromRGB(255, 180, 60),
	Godly     = Color3.fromRGB(255, 80, 80),
	Ancient   = Color3.fromRGB(180, 60, 255),
	Unique    = Color3.fromRGB(255, 255, 255),
}

local Database = {
	Weapons = ItemData;
	Pets = PetData;
}

local AssetURL = "http://www.roblox.com/Thumbs/Asset.ashx?format=png&width=250&height=250&assetId="
local function GetImage(Image)
	_G.Cache = _G.Cache or {}
	if _G.Cache[Image] ~= nil then
		return _G.Cache[Image]
	else
		local NewImage = (tonumber(Image) and AssetURL .. Image) or Image
		NewImage = NewImage .. "&bust=" .. math.random(1, 10000)
		_G.Cache[Image] = NewImage
		return NewImage
	end
end

--============================================================
-- 2. ЛОКАЛЬНЫЙ ИНВЕНТАРЬ ИГРОКА (вместо запроса к серверу)
--============================================================

_G.PlayerData = _G.PlayerData or {
	Weapons = { Owned = { DefaultKnife = 1, DefaultGun = 1, ChromaKnife = 1, GodlyKnife = 1, AncientGun = 1 } };
	Pets    = { Owned = { Dog = 1, Dragon = 1, Phoenix = 1 } };
}

--============================================================
-- 3. ЛОКАЛЬНЫЙ СТЕЙТ СЕССИИ ОБМЕНА (DebugTradeTable)
--============================================================

local DebugTradeTable = {
	Player1 = { Player = game.Players.LocalPlayer; Offer = {}; Accepted = false; };
	Player2 = { Player = nil; Name = "TestPlayer"; Offer = {}; Accepted = false; };
}

-- Режим наполнения: "Player1" или "Player2" — кому уходит предмет по клику в инвентаре
local DebugMode = "Player1"

local function GetTradePlayers(_)
	-- В песочнице LocalPlayer всегда выступает как Player1
	return "Player1", "Player2"
end

--============================================================
-- 4. ССЫЛКИ НА GUI (как в оригинале)
--============================================================

local MainGUI = script.Parent.Game
local MainGUI2 = game.Players.LocalPlayer.PlayerGui
local RequestFrame = MainGUI.Leaderboard.Container.TradeRequest
local TradeGUI = MainGUI2.Trade
local InventoryFrame = TradeGUI.Container.Items.Main.Weapons.Items.Container.Current.Container
local PetsFrame = TradeGUI.Container.Items.Main.Pets.Items.Container.Current.Container

--============================================================
-- 5. ОРИГИНАЛЬНАЯ ЛОГИКА ОТОБРАЖЕНИЯ ЗАПРОСА
--============================================================

local function ShowRequest(Player2Name, IsSending)
	if not IsSending then
		RequestFrame.Accepting.Visible = false
		RequestFrame.Sending.Visible = true
		RequestFrame.Sending.Username.Text = Player2Name
		TradeGUI.Container.Trade.Offer2.Username.Text = "(" .. Player2Name .. ")"
		MainGUI.Leaderboard.Inspect.Username.Text = Player2Name
	else
		RequestFrame.Accepting.Visible = true
		RequestFrame.Sending.Visible = false
		RequestFrame.Accepting.Username.Text = Player2Name
		TradeGUI.Container.Trade.Offer2.Username.Text = "(" .. Player2Name .. ")"
	end
	RequestFrame.Visible = true
	TradeGUI.Container.Trade.Offer2.Username.Text = "(" .. Player2Name .. ")"
end

--============================================================
-- 6. КУЛДАУН (без изменений)
--============================================================

local Connections = {}
local CooldownRunning = false
local Cooldown = 6
local function ResetCooldown()
	MainGUI2.Trade.Container.Trade.Offer2.Accepted.Visible = false
	Cooldown = 6
	MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Title.Text = " Please wait (" .. Cooldown .. ") before accepting."
	if not CooldownRunning then
		MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Visible = true
		CooldownRunning = true
		repeat
			task.wait(1)
			Cooldown = Cooldown - 1
			MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Title.Text = " Please wait (" .. Cooldown .. ") before accepting."
		until Cooldown <= 0
		CooldownRunning = false
		MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Visible = false
	else
		Cooldown = 6
	end
end

--============================================================
-- 7. ОРИГИНАЛЬНАЯ UpdateTrade (без изменений в отрисовке,
--    только клик по предмету теперь убирает его из ЛОКАЛЬНОГО стейта)
--============================================================

local function RemoveOfferLocal(OwnerKey, ItemID, Category)
	local Offer = DebugTradeTable[OwnerKey].Offer
	for i = #Offer, 1, -1 do
		if Offer[i][1] == ItemID and Offer[i][3] == Category then
			table.remove(Offer, i)
			break
		end
	end
end

local UpdateTrade

local function AddToOfferLocal(ItemID, Category)
	local Offer = DebugTradeTable[DebugMode].Offer
	for _, entry in pairs(Offer) do
		if entry[1] == ItemID and entry[3] == Category then
			entry[2] = entry[2] + 1
			UpdateTrade(DebugTradeTable)
			return
		end
	end
	table.insert(Offer, { ItemID, 1, Category })
	UpdateTrade(DebugTradeTable)
end

UpdateTrade = function(Trade)
	RequestFrame.Visible = false
	TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = false
	MainGUI2.Trade.Container.Trade.Offer2.Accepted.Visible = false
	MainGUI2.Trade.Container.Trade.Offer1.Accepted.Visible = false

	for _, Frame in pairs(TradeGUI.Container.Trade.Offer1.Container:GetChildren()) do
		if Frame:IsA("Frame") then
			Frame.Container.Icon.Image = ""
			Frame.ItemName.Label.Text = ""
			Frame.Container.Amount.Text = ""
			Frame.ItemName.Visible = false
			Frame.Visible = false
		end
	end
	for _, Frame in pairs(TradeGUI.Container.Trade.Offer2.Container:GetChildren()) do
		if Frame:IsA("Frame") then
			Frame.Container.Icon.Image = ""
			Frame.ItemName.Label.Text = ""
			Frame.Container.Amount.Text = ""
			Frame.ItemName.Visible = false
			Frame.Visible = false
		end
	end

	for _, Con in pairs(Connections) do
		Con:Disconnect()
	end
	Connections = {}

	if Trade then
		TradeGUI.Enabled = true
		local MyPlayer, TheirPlayer = GetTradePlayers(Trade)
		local MyOffers = Trade[MyPlayer]["Offer"]
		local TheirOffers = Trade[TheirPlayer]["Offer"]

		for i, OfferTable in pairs(MyOffers) do
			local DB = Database[OfferTable[3]]
			local Slot = TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i]
			Slot.Visible = true
			Slot.Container.Icon.Image = GetImage(DB[OfferTable[1]]["Image"])
			Slot.ItemName.Label.Text = DB[OfferTable[1]]["ItemName"] or DB[OfferTable[1]]["Name"]
			Slot.ItemName.BackgroundColor3 = Rarity[DB[OfferTable[1]]["Rarity"]]
			Slot.Container.Amount.Text = "x" .. OfferTable[2]
			Slot.ItemName.Visible = true
			if DB[OfferTable[1]]["Chroma"] ~= nil then
				Slot.Tags.Chroma.Visible = true
			else
				Slot.Tags.Chroma.Visible = false
			end
			if DB[OfferTable[1]]["Common"] ~= nil then
				Slot.ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
			end
			if OfferTable[2] == 1 or OfferTable[2] == "1" then
				Slot.Container.Amount.Text = ""
			end

			table.insert(Connections, Slot.Container.ActionButton.MouseButton1Click:Connect(function()
				RemoveOfferLocal(MyPlayer, OfferTable[1], OfferTable[3])
				UpdateTrade(DebugTradeTable)
			end))
		end

		for i, OfferTable in pairs(TheirOffers) do
			local DB = Database[OfferTable[3]]
			local Slot = TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i]
			Slot.Container.Icon.Image = GetImage(DB[OfferTable[1]]["Image"])
			Slot.ItemName.Label.Text = DB[OfferTable[1]]["ItemName"] or DB[OfferTable[1]]["Name"]
			Slot.ItemName.BackgroundColor3 = Rarity[DB[OfferTable[1]]["Rarity"]]
			Slot.Container.Amount.Text = "x" .. OfferTable[2]
			Slot.Visible = true
			Slot.ItemName.Visible = true
			if DB[OfferTable[1]]["Chroma"] ~= nil then
				Slot.Tags.Chroma.Visible = true
			else
				Slot.Tags.Chroma.Visible = false
			end
			if DB[OfferTable[1]]["Common"] ~= nil then
				Slot.ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
			end
			if OfferTable[1] == 1 then
				Slot.Container.Amount.Text = ""
			end
		end

		spawn(ResetCooldown)
	else
		TradeGUI.Enabled = true
		UpdateInventory()
	end
end

--============================================================
-- 8. ОРИГИНАЛЬНАЯ UpdateInventory (клик теперь пишет в локальный стейт)
--============================================================

local RarityValue = {
	Classic = 1, Common = 2, Uncommon = 3, Rare = 4, Legendary = 5,
	Godly = 6, GodIy = 6, Victim = 7, Giveaways = 8, Ancient = 6.5,
	Clown = 10, Unique = 11, Christmas = 1.6, Halloween = 1.5,
}

function UpdateInventory()
	InventoryFrame:ClearAllChildren()
	PetsFrame:ClearAllChildren()

	local InventoryTable = _G.PlayerData.Weapons
	local Inventory = {}
	local PetTable = _G.PlayerData.Pets
	local PetInventory = {}

	for ItemName, Amount in pairs(InventoryTable.Owned) do
		table.insert(Inventory, { ItemName = ItemName, Amount = Amount })
	end
	for ItemName, Amount in pairs(PetTable.Owned) do
		table.insert(PetInventory, { ItemName = ItemName, Amount = Amount })
	end

	table.sort(PetInventory, function(Item1, Item2)
		if RarityValue[PetData[Item1.ItemName].Rarity] ~= RarityValue[PetData[Item2.ItemName].Rarity] then
			return RarityValue[PetData[Item1.ItemName].Rarity] > RarityValue[PetData[Item2.ItemName].Rarity]
		else
			return Item1.Amount > Item2.Amount
		end
	end)

	table.sort(Inventory, function(Item1, Item2)
		if Item1.ItemName == "DefaultKnife" then return true
		elseif Item2.ItemName == "DefaultKnife" then return false
		elseif Item1.ItemName == "DefaultGun" then return true
		elseif Item2.ItemName == "DefaultGun" then return false end
		if RarityValue[ItemData[Item1.ItemName].Rarity] ~= RarityValue[ItemData[Item2.ItemName].Rarity] then
			return RarityValue[ItemData[Item1.ItemName].Rarity] > RarityValue[ItemData[Item2.ItemName].Rarity]
		else
			return Item1.Amount > Item2.Amount
		end
	end)

	for _, iData in pairs(Inventory) do
		local ItemName = iData.ItemName
		local Amount = iData.Amount
		local CurrentItemData = ItemData[ItemName]

		local NewSlot = script.Item:Clone()
		NewSlot.Parent = InventoryFrame
		NewSlot.Container.Icon.Image = GetImage(CurrentItemData.Image)
		NewSlot.ItemName.Label.Text = CurrentItemData.ItemName
		NewSlot.Name = CurrentItemData.ItemName
		NewSlot.ItemName.BackgroundColor3 = Rarity[CurrentItemData.Rarity]
		if CurrentItemData.Rarity == "Common" then
			NewSlot.ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
		end
		if CurrentItemData.Chroma ~= nil then
			NewSlot.Tags.Chroma.Visible = true
		end
		if Amount > 1 then
			NewSlot.Container.Amount.Text = "x" .. Amount
			NewSlot.Visible = true
		elseif Amount == 1 then
			NewSlot.Container.Amount.Text = ""
			NewSlot.Visible = true
		end

		NewSlot.Container.Button.MouseButton1Click:Connect(function()
			AddToOfferLocal(ItemName, "Weapons")
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false
		end)
	end

	for _, iData in pairs(PetInventory) do
		local ItemName = iData.ItemName
		local Amount = iData.Amount
		local CurrentItemData = PetData[ItemName]

		local NewSlot = script.Item:Clone()
		NewSlot.Parent = PetsFrame
		NewSlot.Container.Icon.Image = GetImage(CurrentItemData.Image)
		NewSlot.ItemName.Label.Text = CurrentItemData.Name
		NewSlot.Name = CurrentItemData.Name
		NewSlot.ItemName.BackgroundColor3 = Rarity[CurrentItemData.Rarity]
		if CurrentItemData.Rarity == "Common" then
			NewSlot.ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
		end
		if CurrentItemData.Chroma ~= nil then
			NewSlot.Tags.Chroma.Visible = true
		end
		if Amount > 1 then
			NewSlot.Container.Amount.Text = "x" .. Amount
			NewSlot.Visible = true
		elseif Amount == 1 then
			NewSlot.Container.Amount.Text = ""
			NewSlot.Visible = true
		end

		NewSlot.Container.Button.MouseButton1Click:Connect(function()
			AddToOfferLocal(ItemName, "Pets")
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false
		end)
	end
end

--============================================================
-- 9. КНОПКИ ОРИГИНАЛЬНОГО ИНТЕРФЕЙСА (заменены только сетевые вызовы)
--============================================================

RequestFrame.Accepting.Accept.MouseButton1Click:Connect(function()
	UpdateTrade(DebugTradeTable)
end)

RequestFrame.Accepting.Decline.MouseButton1Click:Connect(function()
	RequestFrame.Visible = false
end)

RequestFrame.Sending.Cancel.MouseButton1Click:Connect(function()
	RequestFrame.Visible = false
end)

TradeGUI.Container.Trade.Actions.Accept.Cancel.ActionButton.MouseButton1Click:Connect(function()
	MainGUI2.Trade.Container.Trade.Offer1.Accepted.Visible = false
	TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false
	TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false
	TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = false
	DebugTradeTable.Player1.Accepted = false
end)

TradeGUI.Container.Trade.Actions.Decline.ActionButton.MouseButton1Click:Connect(function()
	TradeGUI.Enabled = false
end)

local LastAccept = os.clock()
TradeGUI.Container.Trade.Actions.Accept.ActionButton.MouseButton1Click:Connect(function()
	if CooldownRunning == false and os.clock() - LastAccept >= 1 and not MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Visible then
		LastAccept = os.clock()
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = true
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = true
	end
end)

TradeGUI.Container.Trade.Actions.Accept.Confirm.ActionButton.MouseButton1Click:Connect(function()
	if CooldownRunning == false and os.clock() - LastAccept >= 1 and not MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Visible and TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible then
		LastAccept = os.clock()
		MainGUI2.Trade.Container.Trade.Offer1.Accepted.Visible = true
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false
		TradeGUI.Container.Trade.Actions.Accept.Cancel.Active = true
		TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = true
		DebugTradeTable.Player1.Accepted = true

		-- если оба "подтвердили" — проигрываем оригинальную анимацию завершения
		if DebugTradeTable.Player2.Accepted then
			task.wait(0.5)
			TradeGUI.Enabled = false
		end
	end
end)

local searchbar = TradeGUI.Container.Items.Tabs.Search.Container.SearchText
local function UpdateSearch(frame, container)
	local InputText = string.upper(searchbar.Text)
	for _, button in pairs(container:GetChildren()) do
		if button:IsA("Frame") then
			button.Visible = (InputText == "" or string.find(string.upper(button.Name), InputText) ~= nil)
			frame.CanvasPosition = Vector2.new(0, 0)
		end
	end
end
searchbar:GetPropertyChangedSignal("Text"):Connect(function()
	UpdateSearch(InventoryFrame.Parent, InventoryFrame.Parent.Container)
	UpdateSearch(PetsFrame.Parent, PetsFrame.Parent.Container)
end)

local PetsButton = TradeGUI.Container.Items.Tabs.Pets.View
local WeaponsButton = TradeGUI.Container.Items.Tabs.Weapons.View
PetsButton.MouseButton1Click:Connect(function()
	PetsButton.Parent.ViewBorder.Visible = true
	PetsButton.Parent.DontView.Visible = false
	WeaponsButton.Parent.DontView.Visible = true
	WeaponsButton.Parent.ViewBorder.Visible = true
	PetsFrame.Parent.Visible = true
	InventoryFrame.Parent.Visible = false
end)
WeaponsButton.MouseButton1Click:Connect(function()
	WeaponsButton.Parent.ViewBorder.Visible = true
	WeaponsButton.Parent.DontView.Visible = false
	PetsButton.Parent.ViewBorder.Visible = true
	PetsButton.Parent.DontView.Visible = true
	PetsFrame.Parent.Visible = false
	InventoryFrame.Parent.Visible = true
end)

--============================================================
-- 10. ПАНЕЛЬ ОТЛАДКИ (Instance.new, тёмная тема, скруглённые углы)
--============================================================

local function CreateDebugPanel()
	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "TradeDebugPanel"
	ScreenGui.ResetOnSpawn = false
	ScreenGui.Parent = MainGUI2

	local Panel = Instance.new("Frame")
	Panel.Name = "Panel"
	Panel.Size = UDim2.new(0, 230, 0, 250)
	Panel.Position = UDim2.new(0, 20, 0, 20)
	Panel.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
	Panel.BorderSizePixel = 0
	Panel.Active = true
	Panel.Draggable = true
	Panel.Parent = ScreenGui

	local Corner = Instance.new("UICorner")
	Corner.CornerRadius = UDim.new(0, 10)
	Corner.Parent = Panel

	local Layout = Instance.new("UIListLayout")
	Layout.Padding = UDim.new(0, 6)
	Layout.SortOrder = Enum.SortOrder.LayoutOrder
	Layout.Parent = Panel

	local Padding = Instance.new("UIPadding")
	Padding.PaddingTop = UDim.new(0, 8)
	Padding.PaddingLeft = UDim.new(0, 8)
	Padding.PaddingRight = UDim.new(0, 8)
	Padding.PaddingBottom = UDim.new(0, 8)
	Padding.Parent = Panel

	local Title = Instance.new("TextLabel")
	Title.Size = UDim2.new(1, 0, 0, 20)
	Title.BackgroundTransparency = 1
	Title.Text = "TRADE DEBUG SANDBOX"
	Title.TextColor3 = Color3.fromRGB(255, 255, 255)
	Title.Font = Enum.Font.GothamBold
	Title.TextSize = 13
	Title.LayoutOrder = 1
	Title.Parent = Panel

	local function StyledButton(text, order)
		local Btn = Instance.new("TextButton")
		Btn.Size = UDim2.new(1, 0, 0, 28)
		Btn.BackgroundColor3 = Color3.fromRGB(45, 45, 52)
		Btn.Text = text
		Btn.TextColor3 = Color3.fromRGB(230, 230, 230)
		Btn.Font = Enum.Font.Gotham
		Btn.TextSize = 12
		Btn.LayoutOrder = order
		Btn.Parent = Panel
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = Btn
		return Btn
	end

	local NameBox = Instance.new("TextBox")
	NameBox.Size = UDim2.new(1, 0, 0, 28)
	NameBox.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
	NameBox.Text = DebugTradeTable.Player2.Name
	NameBox.PlaceholderText = "Имя второго участника"
	NameBox.TextColor3 = Color3.fromRGB(230, 230, 230)
	NameBox.Font = Enum.Font.Gotham
	NameBox.TextSize = 12
	NameBox.LayoutOrder = 2
	NameBox.Parent = Panel
	local nc = Instance.new("UICorner")
	nc.CornerRadius = UDim.new(0, 6)
	nc.Parent = NameBox

	NameBox:GetPropertyChangedSignal("Text"):Connect(function()
		DebugTradeTable.Player2.Name = (NameBox.Text ~= "" and NameBox.Text) or "TestPlayer"
	end)

	local InitButton = StyledButton("Инициализировать сессию", 3)
	InitButton.MouseButton1Click:Connect(function()
		ShowRequest(DebugTradeTable.Player2.Name, false)
	end)

	local ModeRow = Instance.new("Frame")
	ModeRow.Size = UDim2.new(1, 0, 0, 28)
	ModeRow.BackgroundTransparency = 1
	ModeRow.LayoutOrder = 4
	ModeRow.Parent = Panel

	local RowLayout = Instance.new("UIListLayout")
	RowLayout.FillDirection = Enum.FillDirection.Horizontal
	RowLayout.Padding = UDim.new(0, 6)
	RowLayout.Parent = ModeRow

	local Mode1Btn = Instance.new("TextButton")
	Mode1Btn.Size = UDim2.new(0.5, -3, 1, 0)
	Mode1Btn.Text = "Игрок 1"
	Mode1Btn.Font = Enum.Font.Gotham
	Mode1Btn.TextSize = 12
	Mode1Btn.TextColor3 = Color3.new(1, 1, 1)
	Mode1Btn.Parent = ModeRow
	local m1c = Instance.new("UICorner"); m1c.CornerRadius = UDim.new(0, 6); m1c.Parent = Mode1Btn

	local Mode2Btn = Instance.new("TextButton")
	Mode2Btn.Size = UDim2.new(0.5, -3, 1, 0)
	Mode2Btn.Text = "Игрок 2"
	Mode2Btn.Font = Enum.Font.Gotham
	Mode2Btn.TextSize = 12
	Mode2Btn.TextColor3 = Color3.new(1, 1, 1)
	Mode2Btn.Parent = ModeRow
	local m2c = Instance.new("UICorner"); m2c.CornerRadius = UDim.new(0, 6); m2c.Parent = Mode2Btn

	local function RefreshModeButtons()
		Mode1Btn.BackgroundColor3 = (DebugMode == "Player1") and Color3.fromRGB(70, 130, 220) or Color3.fromRGB(45, 45, 52)
		Mode2Btn.BackgroundColor3 = (DebugMode == "Player2") and Color3.fromRGB(70, 130, 220) or Color3.fromRGB(45, 45, 52)
	end
	RefreshModeButtons()

	Mode1Btn.MouseButton1Click:Connect(function()
		DebugMode = "Player1"
		RefreshModeButtons()
	end)
	Mode2Btn.MouseButton1Click:Connect(function()
		DebugMode = "Player2"
		RefreshModeButtons()
	end)

	local SimulateButton = StyledButton("Симулировать ответ", 5)
	SimulateButton.MouseButton1Click:Connect(function()
		DebugTradeTable.Player2.Accepted = true
		MainGUI2.Trade.Container.Trade.Offer2.Accepted.Visible = true
	end)

	local EndButton = StyledButton("Завершить сессию", 6)
	EndButton.MouseButton1Click:Connect(function()
		TradeGUI.Enabled = false
		RequestFrame.Visible = false
		DebugTradeTable.Player1.Offer = {}
		DebugTradeTable.Player2.Offer = {}
		DebugTradeTable.Player1.Accepted = false
		DebugTradeTable.Player2.Accepted = false
		UpdateTrade(nil)
	end)
end

CreateDebugPanel()

--============================================================
-- 11. СТАРТ
--============================================================

UpdateInventory()
