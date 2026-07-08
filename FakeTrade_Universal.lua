--[[
	FakeTrade_Universal.lua
	--------------------------------------------------------------
	ВИЗУАЛЬНЫЙ ЛОКАЛЬНЫЙ СИМУЛЯТОР ТРЕЙДА (PC + планшет + телефон)
	--------------------------------------------------------------
	Полностью самодостаточный скрипт: не ссылается на script.Parent
	и не использует чужие шаблоны/пути из других скриптов игры —
	поэтому работает независимо от того, куда и как его положили
	или запустили. Всё UI строится кодом с нуля.

	Ничего не отправляется на сервер. Ничьи предметы никуда не
	передаются. Видно только тебе. Один файл — под все устройства,
	раскладка подстраивается под размер экрана автоматически.

	Куда положить (рекомендуется):
	StarterPlayer -> StarterPlayerScripts -> (LocalScript)
--]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

----------------------------------------------------------------
-- Определяем тип устройства
----------------------------------------------------------------

local IsTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

----------------------------------------------------------------
-- Синхронизация данных (как в оригинальных Trade-скриптах игры)
----------------------------------------------------------------

local SyncedData = {}
local function GetSyncData(DataName)
	if SyncedData[DataName] == nil then
		local ok, result = pcall(function()
			return game.ReplicatedStorage.GetSyncData:InvokeServer(DataName)
		end)
		if ok then
			SyncedData[DataName] = result
		else
			warn("[FakeTrade] Не удалось получить данные: " .. DataName .. " — " .. tostring(result))
			SyncedData[DataName] = {}
		end
	end
	return SyncedData[DataName]
end

local okEvt, updEvt = pcall(function()
	return game.ReplicatedStorage.UpdateSyncedData
end)
if okEvt and updEvt then
	updEvt.OnClientEvent:Connect(function(DataName, Data)
		SyncedData[DataName] = Data
	end)
end

local ItemData = GetSyncData("Item")
local PetData = GetSyncData("Pets")
local Rarity = GetSyncData("Rarity")

local Database = {
	Weapons = ItemData,
	Pets = PetData,
}

_G.Cache = _G.Cache or {}
local AssetURL = "http://www.roblox.com/Thumbs/Asset.ashx?format=png&width=250&height=250&assetId="
local function GetImage(Image)
	if Image == nil then return "" end
	if _G.Cache[Image] ~= nil then
		return _G.Cache[Image]
	else
		local NewImage = (tonumber(Image) and AssetURL .. Image) or Image
		NewImage = NewImage .. "&bust=" .. math.random(1, 10000)
		_G.Cache[Image] = NewImage
		return NewImage
	end
end

local RarityColorFallback = Color3.fromRGB(106, 106, 106)

----------------------------------------------------------------
-- Ждём реальный инвентарь игрока (заполняется другими скриптами игры)
----------------------------------------------------------------

local waited = 0
repeat
	task.wait(0.1)
	waited = waited + 0.1
until (_G.PlayerData ~= nil and _G.PlayerData.Weapons ~= nil and _G.PlayerData.Pets ~= nil) or waited > 15

local HasRealInventory = (_G.PlayerData ~= nil and _G.PlayerData.Weapons ~= nil and _G.PlayerData.Pets ~= nil)
if not HasRealInventory then
	warn("[FakeTrade] _G.PlayerData не появился за 15 секунд — левая сторона будет пустой, пока данные не подгрузятся.")
end

----------------------------------------------------------------
-- Тема оформления
----------------------------------------------------------------

local Theme = {
	Background = Color3.fromRGB(24, 25, 31),
	Panel      = Color3.fromRGB(32, 33, 41),
	PanelAlt   = Color3.fromRGB(40, 42, 51),
	Accent     = Color3.fromRGB(88, 101, 242),
	AccentHov  = Color3.fromRGB(108, 121, 255),
	Green      = Color3.fromRGB(87, 201, 122),
	Red        = Color3.fromRGB(220, 90, 90),
	Text       = Color3.fromRGB(235, 235, 240),
	SubText    = Color3.fromRGB(160, 162, 175),
	Stroke     = Color3.fromRGB(55, 57, 68),
}

-- Размеры адаптируются под сенсорные устройства (крупнее — легче попасть пальцем)
local Sizes = {
	CardSize     = IsTouch and UDim2.new(0, 84, 0, 96) or UDim2.new(0, 70, 0, 80),
	CardPad      = IsTouch and 8 or 6,
	LauncherSize = IsTouch and UDim2.new(0, 64, 0, 64) or UDim2.new(0, 54, 0, 54),
	ButtonHeight = IsTouch and 42 or 34,
	FontTitle    = IsTouch and 16 or 14,
}

----------------------------------------------------------------
-- Утилиты для создания UI
----------------------------------------------------------------

local function New(class, props, children)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		inst[k] = v
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	return inst
end

local function Corner(radius)
	return New("UICorner", { CornerRadius = UDim.new(0, radius or 10) })
end

local function Stroke(color, thickness, transparency)
	return New("UIStroke", {
		Color = color or Theme.Stroke,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
	})
end

local function Pad(a, b, c, d)
	return New("UIPadding", {
		PaddingTop = UDim.new(0, a or 0),
		PaddingRight = UDim.new(0, b or a or 0),
		PaddingBottom = UDim.new(0, c or a or 0),
		PaddingLeft = UDim.new(0, d or b or a or 0),
	})
end

local function Tween(inst, props, time, style)
	TweenService:Create(inst, TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad), props):Play()
end

local function HoverButton(button, baseColor, hoverColor)
	-- на телефоне/планшете MouseEnter не сработает, но это не критично — цвет всё равно есть по умолчанию
	button.MouseEnter:Connect(function()
		Tween(button, { BackgroundColor3 = hoverColor })
	end)
	button.MouseLeave:Connect(function()
		Tween(button, { BackgroundColor3 = baseColor })
	end)
end

----------------------------------------------------------------
-- Корневой ScreenGui
----------------------------------------------------------------

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local ScreenGui = New("ScreenGui", {
	Name = "FakeTradeGui",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 50,
	IgnoreGuiInset = false,
	Parent = PlayerGui,
})

----------------------------------------------------------------
-- Плавающая кнопка-переключатель панели вызова
----------------------------------------------------------------

local LauncherButton = New("TextButton", {
	Name = "Launcher",
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	Size = Sizes.LauncherSize,
	BackgroundColor3 = Theme.Accent,
	Text = "🔁",
	TextSize = IsTouch and 26 or 22,
	Font = Enum.Font.GothamBold,
	TextColor3 = Color3.new(1, 1, 1),
	AutoButtonColor = false,
	ZIndex = 10,
}, { Corner(999), Stroke(Color3.new(1, 1, 1), 1, 0.85) })
HoverButton(LauncherButton, Theme.Accent, Theme.AccentHov)

----------------------------------------------------------------
-- Панель вызова фейкового трейда (ник + кнопка)
----------------------------------------------------------------

local CallerPanel = New("Frame", {
	Name = "CallerPanel",
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16 - Sizes.LauncherSize.Y.Offset - 12),
	Size = UDim2.new(0, 270, 0, IsTouch and 150 or 128),
	BackgroundColor3 = Theme.Panel,
	Visible = false,
	ZIndex = 10,
}, { Corner(14), Stroke(), Pad(14, 14, 14, 14) })

New("TextLabel", {
	Parent = CallerPanel,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 20),
	Text = "Вызвать трейд (визуально)",
	Font = Enum.Font.GothamBold,
	TextSize = Sizes.FontTitle,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
})

local NickBox = New("TextBox", {
	Parent = CallerPanel,
	Position = UDim2.new(0, 0, 0, 28),
	Size = UDim2.new(1, 0, 0, Sizes.ButtonHeight),
	BackgroundColor3 = Theme.PanelAlt,
	PlaceholderText = "Введи ник игрока...",
	PlaceholderColor3 = Theme.SubText,
	Text = "",
	Font = Enum.Font.Gotham,
	TextSize = 14,
	TextColor3 = Theme.Text,
	ClearTextOnFocus = false,
}, { Corner(8), Pad(0, 10, 0, 10), Stroke() })

local CallButton = New("TextButton", {
	Parent = CallerPanel,
	Position = UDim2.new(0, 0, 0, 28 + Sizes.ButtonHeight + 10),
	Size = UDim2.new(1, 0, 0, Sizes.ButtonHeight),
	BackgroundColor3 = Theme.Accent,
	Text = "Прислать себе трейд",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.new(1, 1, 1),
	AutoButtonColor = false,
}, { Corner(8) })
HoverButton(CallButton, Theme.Accent, Theme.AccentHov)

LauncherButton.MouseButton1Click:Connect(function()
	CallerPanel.Visible = not CallerPanel.Visible
end)

----------------------------------------------------------------
-- Всплывающее уведомление о запросе на трейд
----------------------------------------------------------------

local RequestPopup = New("Frame", {
	Name = "RequestPopup",
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, -160),
	Size = UDim2.new(0, 340, 0, IsTouch and 140 or 120),
	BackgroundColor3 = Theme.Panel,
	Visible = false,
	ZIndex = 20,
}, { Corner(14), Stroke(), Pad(16, 16, 16, 16) })

New("TextLabel", {
	Parent = RequestPopup,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 20),
	Text = "Запрос на трейд",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Theme.SubText,
	TextXAlignment = Enum.TextXAlignment.Left,
})

local RequestName = New("TextLabel", {
	Parent = RequestPopup,
	Position = UDim2.new(0, 0, 0, 22),
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 26),
	Text = "Игрок",
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
})

local DeclineBtn = New("TextButton", {
	Parent = RequestPopup,
	Position = UDim2.new(0, 0, 1, -Sizes.ButtonHeight),
	Size = UDim2.new(0.48, 0, 0, Sizes.ButtonHeight),
	BackgroundColor3 = Theme.PanelAlt,
	Text = "Отклонить",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Theme.Text,
	AutoButtonColor = false,
}, { Corner(8), Stroke() })
HoverButton(DeclineBtn, Theme.PanelAlt, Theme.Red)

local AcceptBtn = New("TextButton", {
	Parent = RequestPopup,
	Position = UDim2.new(0.52, 0, 1, -Sizes.ButtonHeight),
	Size = UDim2.new(0.48, 0, 0, Sizes.ButtonHeight),
	BackgroundColor3 = Theme.Green,
	Text = "Принять",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.new(1, 1, 1),
	AutoButtonColor = false,
}, { Corner(8) })
HoverButton(AcceptBtn, Theme.Green, Color3.fromRGB(105, 220, 140))

local function ShowPopup(name)
	RequestName.Text = name
	RequestPopup.Visible = true
	RequestPopup.Position = UDim2.new(0.5, 0, 0, -160)
	Tween(RequestPopup, { Position = UDim2.new(0.5, 0, 0, 24) }, 0.25, Enum.EasingStyle.Back)
end

local function HidePopup()
	Tween(RequestPopup, { Position = UDim2.new(0.5, 0, 0, -160) }, 0.2)
	task.delay(0.2, function()
		RequestPopup.Visible = false
	end)
end

----------------------------------------------------------------
-- Окно трейда (адаптивное: PC / планшет / телефон)
----------------------------------------------------------------

local TradeWindow = New("Frame", {
	Name = "TradeWindow",
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0.94, 0, 0.9, 0),
	BackgroundColor3 = Theme.Background,
	Visible = false,
	ZIndex = 5,
}, { Corner(16), Stroke(Theme.Stroke, 1) })

New("UISizeConstraint", {
	Parent = TradeWindow,
	MinSize = Vector2.new(320, 420),
	MaxSize = Vector2.new(860, 580),
})

-- Верхняя панель
local TopBar = New("Frame", {
	Parent = TradeWindow,
	Size = UDim2.new(1, 0, 0, IsTouch and 60 or 54),
	BackgroundColor3 = Theme.Panel,
	ZIndex = 6,
}, { Corner(16) })
New("Frame", {
	Parent = TopBar,
	Position = UDim2.new(0, 0, 1, -16),
	Size = UDim2.new(1, 0, 0, 16),
	BackgroundColor3 = Theme.Panel,
	BorderSizePixel = 0,
	ZIndex = 5,
})

New("TextLabel", {
	Parent = TopBar,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 16, 0, 0),
	Size = UDim2.new(1, -70, 1, 0),
	Text = "Трейд (визуальный, локальный)",
	Font = Enum.Font.GothamBold,
	TextSize = IsTouch and 15 or 16,
	TextColor3 = Theme.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 7,
})

local CloseButton = New("TextButton", {
	Parent = TopBar,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	Size = UDim2.new(0, IsTouch and 38 or 30, 0, IsTouch and 38 or 30),
	BackgroundColor3 = Theme.PanelAlt,
	Text = "✕",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Theme.Text,
	AutoButtonColor = false,
	ZIndex = 7,
}, { Corner(8) })
HoverButton(CloseButton, Theme.PanelAlt, Theme.Red)

----------------------------------------------------------------
-- Контейнер с двумя сторонами — раскладка меняется динамически
-- (рядом на широком экране, друг под другом на узком/портретном)
----------------------------------------------------------------

local SidesContainer = New("Frame", {
	Parent = TradeWindow,
	Position = UDim2.new(0, 12, 0, (IsTouch and 60 or 54) + 8),
	Size = UDim2.new(1, -24, 1, -(IsTouch and 60 or 54) - 8 - 56),
	BackgroundTransparency = 1,
})

local function BuildSide(labelText)
	local Side = New("Frame", {
		Parent = SidesContainer,
		BackgroundTransparency = 1,
	})

	local Layout = New("UIListLayout", {
		Parent = Side,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	})

	local NameLabel = New("TextLabel", {
		Parent = Side,
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = labelText,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = Theme.SubText,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	})

	-- Оффер (то что "положено" в трейд)
	local OfferFrame = New("Frame", {
		Parent = Side,
		Size = UDim2.new(1, 0, 0, IsTouch and 112 or 96),
		BackgroundColor3 = Theme.Panel,
		LayoutOrder = 2,
	}, { Corner(10), Stroke(), Pad(8, 8, 8, 8) })

	local OfferScroller = New("ScrollingFrame", {
		Parent = OfferFrame,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	New("UIGridLayout", {
		Parent = OfferScroller,
		CellSize = Sizes.CardSize,
		CellPadding = UDim2.new(0, Sizes.CardPad, 0, Sizes.CardPad),
	})

	-- Табы + инвентарь
	local Tabs = New("Frame", {
		Parent = Side,
		Size = UDim2.new(1, 0, 0, IsTouch and 34 or 28),
		BackgroundTransparency = 1,
		LayoutOrder = 3,
	}, { New("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }) })

	local WeaponsTab = New("TextButton", {
		Parent = Tabs,
		Size = UDim2.new(0, IsTouch and 100 or 90, 1, 0),
		BackgroundColor3 = Theme.Accent,
		Text = "Оружие",
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
	}, { Corner(6) })

	local PetsTab = New("TextButton", {
		Parent = Tabs,
		Size = UDim2.new(0, IsTouch and 100 or 90, 1, 0),
		BackgroundColor3 = Theme.PanelAlt,
		Text = "Питомцы",
		Font = Enum.Font.GothamBold,
		TextSize = 12,
		TextColor3 = Theme.Text,
		AutoButtonColor = false,
	}, { Corner(6) })

	local InvFrame = New("Frame", {
		Parent = Side,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundColor3 = Theme.Panel,
		LayoutOrder = 4,
	}, { Corner(10), Stroke(), Pad(8, 8, 8, 8), New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }) })

	local InvScroller = New("ScrollingFrame", {
		Parent = InvFrame,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	})
	New("UIGridLayout", {
		Parent = InvScroller,
		CellSize = Sizes.CardSize,
		CellPadding = UDim2.new(0, Sizes.CardPad, 0, Sizes.CardPad),
	})

	return {
		Frame = Side,
		OfferScroller = OfferScroller,
		InvScroller = InvScroller,
		WeaponsTab = WeaponsTab,
		PetsTab = PetsTab,
	}
end

local LeftSide = BuildSide("ТВОЙ ОФФЕР (реальный инвентарь)")
local RightSide = BuildSide("ИХ ОФФЕР (вся база предметов)")

----------------------------------------------------------------
-- Динамическая раскладка: рядом (широкий экран) / друг под другом (узкий)
----------------------------------------------------------------

local function RelayoutSides()
	local absSize = TradeWindow.AbsoluteSize
	local isPortraitNarrow = absSize.X < absSize.Y or absSize.X < 560

	if isPortraitNarrow then
		LeftSide.Frame.Size = UDim2.new(1, 0, 0.5, -4)
		LeftSide.Frame.Position = UDim2.new(0, 0, 0, 0)
		RightSide.Frame.Size = UDim2.new(1, 0, 0.5, -4)
		RightSide.Frame.Position = UDim2.new(0, 0, 0.5, 4)
	else
		LeftSide.Frame.Size = UDim2.new(0.5, -6, 1, 0)
		LeftSide.Frame.Position = UDim2.new(0, 0, 0, 0)
		RightSide.Frame.Size = UDim2.new(0.5, -6, 1, 0)
		RightSide.Frame.Position = UDim2.new(0.5, 6, 0, 0)
	end
end

TradeWindow:GetPropertyChangedSignal("AbsoluteSize"):Connect(RelayoutSides)
RelayoutSides()

----------------------------------------------------------------
-- Нижняя панель: подтвердить / очистить
----------------------------------------------------------------

local BottomBar = New("Frame", {
	Parent = TradeWindow,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -10),
	Size = UDim2.new(1, -24, 0, IsTouch and 46 or 40),
	BackgroundTransparency = 1,
})

local ConfirmButton = New("TextButton", {
	Parent = BottomBar,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.new(0, IsTouch and 190 or 200, 1, 0),
	BackgroundColor3 = Theme.Green,
	Text = "✓ Подтвердить сделку",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.new(1, 1, 1),
	AutoButtonColor = false,
}, { Corner(8) })
HoverButton(ConfirmButton, Theme.Green, Color3.fromRGB(105, 220, 140))

local ClearButton = New("TextButton", {
	Parent = BottomBar,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(0, IsTouch and 150 or 160, 1, 0),
	BackgroundColor3 = Theme.PanelAlt,
	Text = "Очистить оффер",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Theme.Text,
	AutoButtonColor = false,
}, { Corner(8), Stroke() })
HoverButton(ClearButton, Theme.PanelAlt, Theme.Red)

----------------------------------------------------------------
-- Логика данных офферов
----------------------------------------------------------------

local LeftOffer = {}
local RightOffer = {}

local function GetRarityColor(dbType, itemName)
	local entry = Database[dbType] and Database[dbType][itemName]
	if not entry then return RarityColorFallback end
	if entry.Common ~= nil then
		return Color3.fromRGB(106, 106, 106)
	end
	return Rarity[entry.Rarity] or RarityColorFallback
end

local function GetDisplayName(dbType, itemName)
	local entry = Database[dbType] and Database[dbType][itemName]
	if not entry then return itemName end
	return entry.ItemName or entry.Name or itemName
end

local function GetItemImage(dbType, itemName)
	local entry = Database[dbType] and Database[dbType][itemName]
	if not entry then return "" end
	return GetImage(entry.Image)
end

local function CreateCard(parent, dbType, itemName, amount)
	local card = New("Frame", {
		Parent = parent,
		BackgroundColor3 = Theme.PanelAlt,
	}, { Corner(8), Stroke(GetRarityColor(dbType, itemName), 2) })

	New("ImageLabel", {
		Parent = card,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 4, 0, 4),
		Size = UDim2.new(1, -8, 1, -22),
		Image = GetItemImage(dbType, itemName),
		ScaleType = Enum.ScaleType.Fit,
	})

	New("TextLabel", {
		Parent = card,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -2),
		Size = UDim2.new(1, -6, 0, 16),
		Text = GetDisplayName(dbType, itemName),
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = Theme.Text,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	if amount and amount > 1 then
		New("TextLabel", {
			Parent = card,
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 2, 0, 2),
			Size = UDim2.new(0, 40, 0, 16),
			Text = "x" .. amount,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextColor3 = Theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
	end

	local clickBtn = New("TextButton", {
		Parent = card,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
	})

	return card, clickBtn
end

local RerenderOfferCard -- forward declaration

local function IncreaseOffer(offerTable, scroller, dbType, itemName, maxAmount)
	local key = dbType .. ":" .. itemName
	local entry = offerTable[key]
	if entry then
		if maxAmount and entry.amount >= maxAmount then
			return
		end
		entry.amount += 1
	else
		entry = { amount = 1, dbType = dbType, itemName = itemName }
		offerTable[key] = entry
	end
	RerenderOfferCard(offerTable, scroller, dbType, itemName, maxAmount)
end

local function DecreaseOffer(offerTable, scroller, dbType, itemName, maxAmount)
	local key = dbType .. ":" .. itemName
	local entry = offerTable[key]
	if not entry then return end
	entry.amount -= 1
	if entry.amount <= 0 then
		if entry.card then entry.card:Destroy() end
		offerTable[key] = nil
	else
		RerenderOfferCard(offerTable, scroller, dbType, itemName, maxAmount)
	end
end

RerenderOfferCard = function(offerTable, scroller, dbType, itemName, maxAmount)
	local key = dbType .. ":" .. itemName
	local entry = offerTable[key]
	if not entry then return end
	if entry.card then entry.card:Destroy() end

	local card, btn = CreateCard(scroller, dbType, itemName, entry.amount)
	entry.card = card

	btn.MouseButton1Click:Connect(function()
		IncreaseOffer(offerTable, scroller, dbType, itemName, maxAmount)
	end)
	btn.MouseButton2Click:Connect(function()
		DecreaseOffer(offerTable, scroller, dbType, itemName, maxAmount)
	end)
	-- на телефоне ПКМ недоступен — долгое нажатие тоже убирает предмет
	if IsTouch then
		local holdStart = nil
		btn.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.Touch then
				holdStart = tick()
			end
		end)
		btn.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.Touch and holdStart and (tick() - holdStart) > 0.5 then
				DecreaseOffer(offerTable, scroller, dbType, itemName, maxAmount)
			end
			holdStart = nil
		end)
	end
end

local function AddToOffer(offerTable, scroller, dbType, itemName, maxAmount)
	IncreaseOffer(offerTable, scroller, dbType, itemName, maxAmount)
end

local function ClearOffer(offerTable, scroller)
	for key, entry in pairs(offerTable) do
		entry.card:Destroy()
		offerTable[key] = nil
	end
end

----------------------------------------------------------------
-- Заполнение инвентарей
----------------------------------------------------------------

local function FillRealInventory(scroller, dbType, offerTable, offerScroller)
	for _, child in ipairs(scroller:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	if not HasRealInventory then return end
	local owned = (dbType == "Weapons") and _G.PlayerData.Weapons.Owned or _G.PlayerData.Pets.Owned
	for itemName, amount in pairs(owned) do
		if Database[dbType][itemName] then
			local card, btn = CreateCard(scroller, dbType, itemName, amount > 1 and amount or nil)
			btn.MouseButton1Click:Connect(function()
				AddToOffer(offerTable, offerScroller, dbType, itemName, amount)
			end)
		end
	end
end

local function FillFullDatabase(scroller, dbType, offerTable, offerScroller)
	for _, child in ipairs(scroller:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for itemName, _ in pairs(Database[dbType]) do
		local card, btn = CreateCard(scroller, dbType, itemName, nil)
		btn.MouseButton1Click:Connect(function()
			AddToOffer(offerTable, offerScroller, dbType, itemName, nil)
		end)
	end
end

local function SetupTabs(sideData, fillWeapons, fillPets)
	local function selectWeapons()
		sideData.WeaponsTab.BackgroundColor3 = Theme.Accent
		sideData.WeaponsTab.TextColor3 = Color3.new(1, 1, 1)
		sideData.PetsTab.BackgroundColor3 = Theme.PanelAlt
		sideData.PetsTab.TextColor3 = Theme.Text
		fillWeapons()
	end
	local function selectPets()
		sideData.PetsTab.BackgroundColor3 = Theme.Accent
		sideData.PetsTab.TextColor3 = Color3.new(1, 1, 1)
		sideData.WeaponsTab.BackgroundColor3 = Theme.PanelAlt
		sideData.WeaponsTab.TextColor3 = Theme.Text
		fillPets()
	end
	sideData.WeaponsTab.MouseButton1Click:Connect(selectWeapons)
	sideData.PetsTab.MouseButton1Click:Connect(selectPets)
	selectWeapons()
end

SetupTabs(LeftSide,
	function() FillRealInventory(LeftSide.InvScroller, "Weapons", LeftOffer, LeftSide.OfferScroller) end,
	function() FillRealInventory(LeftSide.InvScroller, "Pets", LeftOffer, LeftSide.OfferScroller) end
)

SetupTabs(RightSide,
	function() FillFullDatabase(RightSide.InvScroller, "Weapons", RightOffer, RightSide.OfferScroller) end,
	function() FillFullDatabase(RightSide.InvScroller, "Pets", RightOffer, RightSide.OfferScroller) end
)

----------------------------------------------------------------
-- Кнопки нижней панели
----------------------------------------------------------------

ClearButton.MouseButton1Click:Connect(function()
	ClearOffer(LeftOffer, LeftSide.OfferScroller)
	ClearOffer(RightOffer, RightSide.OfferScroller)
end)

local Confirmed = false
ConfirmButton.MouseButton1Click:Connect(function()
	if Confirmed then return end
	Confirmed = true
	ConfirmButton.Text = "Сделка завершена ✓"
	Tween(ConfirmButton, { BackgroundColor3 = Theme.Accent }, 0.2)
	task.delay(1.4, function()
		TradeWindow.Visible = false
		Confirmed = false
		ConfirmButton.Text = "✓ Подтвердить сделку"
		ConfirmButton.BackgroundColor3 = Theme.Green
	end)
end)

CloseButton.MouseButton1Click:Connect(function()
	TradeWindow.Visible = false
end)

----------------------------------------------------------------
-- Связка: вызов -> попап -> окно трейда
----------------------------------------------------------------

CallButton.MouseButton1Click:Connect(function()
	local name = NickBox.Text
	if name == nil or name:gsub("%s", "") == "" then
		return
	end
	CallerPanel.Visible = false
	ShowPopup(name)
end)

AcceptBtn.MouseButton1Click:Connect(function()
	HidePopup()
	TradeWindow.Visible = true
	RelayoutSides()
end)

DeclineBtn.MouseButton1Click:Connect(function()
	HidePopup()
end)

print("[FakeTrade] Загружен. Устройство: " .. (IsTouch and "телефон/планшет" or "PC"))
