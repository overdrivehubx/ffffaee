-- Path: ReplicatedStorage.GUI.MainPC.Menu/Trade
-- ClassName: LocalScript

local SyncedData = {};
function GetSyncData(DataName) 
	if SyncedData[DataName] == nil then
		SyncedData[DataName] = game.ReplicatedStorage.GetSyncData:InvokeServer(DataName);
	end
	return SyncedData[DataName];
end
game.ReplicatedStorage.UpdateSyncedData.OnClientEvent:connect(function(DataName,Data)
	SyncedData[DataName] = Data;
end)

local ItemData = GetSyncData("Item");
local PetData = GetSyncData("Pets");
local Rarity = GetSyncData("Rarity");

local Database = {
	Weapons = ItemData;
	Pets = PetData;
};

local function PrintTable(Table,Indent)
	local IndentString = "";
	for i = 1,Indent do
		IndentString = IndentString .. "--";
	end
	for Index,Value in pairs(Table) do
		if type(Value) == "table" then
			print(IndentString .. Index .. "{");
			PrintTable(Value,Indent+1);
		else
			print(IndentString .. Index .. ": " .. tostring(Value))
		end;
	end
end

local AssetURL = "http://www.roblox.com/Thumbs/Asset.ashx?format=png&width=250&height=250&assetId=";
local function GetImage(Image) 
	local Return;
	if _G.Cache[Image] ~= nil then 
		return _G.Cache[Image];
	else
		local NewImage = (tonumber(Image) and AssetURL..Image) or Image; 
		NewImage = NewImage .. "&bust="..math.random(1,10000); 
		_G.Cache[Image] = NewImage;
		return NewImage; 
	end;
end;
----------------------------------------------------------------------

local MainGUI = script.Parent.Game;
local MainGUI2 = game.Players.LocalPlayer.PlayerGui
local TradeEvents = game.ReplicatedStorage.Trade;
local RequestFrame = MainGUI.Leaderboard.Container.TradeRequest;
local TradeGUI = MainGUI2.Trade
local InventoryFrame = TradeGUI.Container.Items.Main.Weapons.Items.Container.Current.Container;
local PetsFrame = TradeGUI.Container.Items.Main.Pets.Items.Container.Current.Container;

local function GetTradePlayers(Trade)
	if Trade["Player1"]["Player"] == game.Players.LocalPlayer then
		return "Player1","Player2";
	elseif Trade["Player2"]["Player"] == game.Players.LocalPlayer then
		return "Player2","Player1";
	end;
end

----------------------------

local function ShowRequest(Player2Name,IsSending)
	if not IsSending then
		RequestFrame.Accepting.Visible = false;
		RequestFrame.Sending.Visible = true;
		RequestFrame.Sending.Username.Text = Player2Name 
		TradeGUI.Container.Trade.Offer2.Username.Text = "("..Player2Name .. ")"
        MainGUI.Leaderboard.Inspect.Username.Text = Player2Name
	else
		RequestFrame.Accepting.Visible = true;
		RequestFrame.Sending.Visible = false;
		RequestFrame.Accepting.Username.Text = Player2Name
		TradeGUI.Container.Trade.Offer2.Username.Text = "("..Player2Name .. ")"
	end;
	RequestFrame.Visible = true;
	TradeGUI.Container.Trade.Offer2.Username.Text = "("..Player2Name .. ")"
end





local Connections = {};
local CooldownRunning = false;
local Cooldown = 6;

----------------------------------------------------------------------
-- FAKE TRADE (визуальный, только локально, ничего не уходит на сервер)
----------------------------------------------------------------------
local FakeModeActive = false;   -- включён ли режим фейкового трейда
local FakeTargetName = "Player";
local FakeOffer1 = {};          -- {ItemName, Amount, "Weapons"/"Pets"} — твоя сторона
local FakeOffer2 = {};          -- та же структура — сторона "собеседника"
local FakeAddSide = 1;          -- 1 = добавлять себе, 2 = добавлять собеседнику
local FakeConnections = {};
----------------------------------------------------------------------
function ResetCooldown()
	TradeGUI.Container.Trade.Offer2.Accepted.Visible = false;
	Cooldown = 6;
	TradeGUI.Container.Trade.Actions.Accept.Cooldown.Title.Text = " Please wait (" .. Cooldown .. ") before accepting.";
	if not CooldownRunning then
		TradeGUI.Container.Trade.Actions.Accept.Cooldown.Visible = true;
		CooldownRunning = true;
		repeat 
			wait(1)
			Cooldown = Cooldown - 1;
			TradeGUI.Container.Trade.Actions.Accept.Cooldown.Title.Text = " Please wait (" .. Cooldown .. ") before accepting.";
		until Cooldown <= 0;
		CooldownRunning = false;
		TradeGUI.Container.Trade.Actions.Accept.Cooldown.Visible = false;
	else
		Cooldown = 6;
	end
end



local function UpdateTrade(Trade)
	RequestFrame.Visible = false;
	TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = false
	MainGUI2.Trade.Container.Trade.Offer2.Accepted.Visible = false;
	MainGUI2.Trade.Container.Trade.Offer1.Accepted.Visible = false;

	for _,Frame in pairs(TradeGUI.Container.Trade.Offer1.Container:GetChildren()) do 	if Frame:IsA("Frame") then Frame.Container.Icon.Image = ""; Frame.ItemName.Label.Text = ""; Frame.Container.Amount.Text = ""; Frame.ItemName.Visible = false; Frame.Visible = false; end end
	for _,Frame in pairs(TradeGUI.Container.Trade.Offer2.Container:GetChildren()) do 	if Frame:IsA("Frame") then Frame.Container.Icon.Image = ""; Frame.ItemName.Label.Text = ""; Frame.Container.Amount.Text = ""; Frame.ItemName.Visible = false; Frame.Visible = false; end end
    	
	for _,Con in pairs(Connections) do Con:disconnect() end;
		
	
	if Trade then
		TradeGUI.Enabled = true;
      --[[ local Layout = script.OfferLayout:Clone()
        Layout.Parent = TradeGUI.Container.Trade.Offer1.Container
        local Layout2 = script.OfferLayout:Clone()
        Layout2.Parent = TradeGUI.Container.Trade.Offer2.Container[[]]
		local MyPlayer,TheirPlayer = GetTradePlayers(Trade);
		local MyOffers = Trade[MyPlayer]["Offer"];
		local TheirOffers = Trade[TheirPlayer]["Offer"];
		
		for i,OfferTable in pairs(MyOffers) do
			local DB = Database[OfferTable[3]];
			TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Visible = true
			TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Container.Icon.Image = GetImage( DB[OfferTable[1]]["Image"] );
			TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].ItemName.Label.Text = DB[OfferTable[1]]["ItemName"] or DB[OfferTable[1]]["Name"];
			TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].ItemName.BackgroundColor3 = Rarity[DB[OfferTable[1]]["Rarity"]];
			TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Container.Amount.Text = "x" .. OfferTable[2];
            TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].ItemName.Visible = true;
			if DB[OfferTable[1]]["Chroma"] ~= nil then
				TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Tags.Chroma.Visible = true
            else
				TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Tags.Chroma.Visible = false;
            end
			if DB[OfferTable[1]]["Common"] ~= nil then
				TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
			end
			if OfferTable[2] == 1 or OfferTable[2] == "1"  then
				TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Container.Amount.Text = ""
			end
                
			table.insert(Connections,TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Container.ActionButton.MouseButton1Click:connect(function()
				TradeEvents.RemoveOffer:FireServer(OfferTable[1],OfferTable[3]);
                TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Visible = false;
				TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Tags.Chroma.Visible = false;

				if Rarity[DB[OfferTable[1]]["Rarity"]] == "Common" then
					TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
				end
				if OfferTable[1] == 1 then
					TradeGUI.Container.Trade.Offer1.Container["NewItem" .. i].Container.Amount.Text = ""
				end
			end));
		end
		
		for i,OfferTable in pairs(TheirOffers) do
			local DB = Database[OfferTable[3]];
			TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].Container.Icon.Image = GetImage(DB[OfferTable[1]]["Image"]);
			TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].ItemName.Label.Text = DB[OfferTable[1]]["ItemName"] or DB[OfferTable[1]]["Name"];
			TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].ItemName.BackgroundColor3 = Rarity[DB[OfferTable[1]]["Rarity"]];
			TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].Container.Amount.Text = "x" .. OfferTable[2];
            TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].Visible = true;
            TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].ItemName.Visible = true;
			if DB[OfferTable[1]]["Chroma"] ~= nil then
				TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].Tags.Chroma.Visible = true
            else
				TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].Tags.Chroma.Visible = false;
			end
			if DB[OfferTable[1]]["Common"] ~= nil then
				TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
			end
			--0.415686, 0.415686, 0.415686
			if Rarity[DB[OfferTable[1]]["Rarity"]] == "Common" or TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].ItemName.BackgroundColor3 == Color3.new(255,255,255) then
				TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
            end
			if OfferTable[2] == 1 then
				TradeGUI.Container.Trade.Offer2.Container["NewItem" .. i].Container.Amount.Text = ""
		end
	end	
     
		spawn(ResetCooldown);
	else
		TradeGUI.Enabled = true;
		UpdateInventory();
	end;
end

----------------------------------------------------------------------
-- FAKE TRADE: локальная отрисовка (копирует стиль UpdateTrade,
-- но НИКОГДА не стреляет TradeEvents:FireServer)
----------------------------------------------------------------------

local function ClearOfferVisuals(OfferContainer)
	for _,Frame in pairs(OfferContainer:GetChildren()) do
		if Frame:IsA("Frame") then
			Frame.Container.Icon.Image = "";
			Frame.ItemName.Label.Text = "";
			Frame.Container.Amount.Text = "";
			Frame.ItemName.Visible = false;
			Frame.Visible = false;
			if Frame:FindFirstChild("Tags") and Frame.Tags:FindFirstChild("Chroma") then
				Frame.Tags.Chroma.Visible = false;
			end
		end
	end
end

local function RemoveFakeItem(Side, Index)
	local OfferList = (Side == 1) and FakeOffer1 or FakeOffer2;
	table.remove(OfferList, Index);
	RenderFakeTrade();
end

function RenderFakeTrade()
	for _,Con in pairs(FakeConnections) do Con:disconnect() end;
	FakeConnections = {};

	ClearOfferVisuals(TradeGUI.Container.Trade.Offer1.Container);
	ClearOfferVisuals(TradeGUI.Container.Trade.Offer2.Container);

	local function DrawSide(OfferList, Container, Side)
		for i,OfferTable in pairs(OfferList) do
			local DB = Database[OfferTable[3]];
			local ItemFrame = Container["NewItem" .. i];
			if ItemFrame then
				local DBEntry = DB[OfferTable[1]];
				ItemFrame.Visible = true;
				ItemFrame.Container.Icon.Image = GetImage(DBEntry["Image"]);
				ItemFrame.ItemName.Label.Text = DBEntry["ItemName"] or DBEntry["Name"];
				ItemFrame.ItemName.BackgroundColor3 = Rarity[DBEntry["Rarity"]];
				ItemFrame.ItemName.Visible = true;
				ItemFrame.Container.Amount.Text = (OfferTable[2] and OfferTable[2] > 1) and ("x" .. OfferTable[2]) or "";

				if ItemFrame:FindFirstChild("Tags") and ItemFrame.Tags:FindFirstChild("Chroma") then
					ItemFrame.Tags.Chroma.Visible = (DBEntry["Chroma"] ~= nil);
				end
				if DBEntry["Common"] ~= nil then
					ItemFrame.ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686);
				end

				table.insert(FakeConnections, ItemFrame.Container.ActionButton.MouseButton1Click:connect(function()
					RemoveFakeItem(Side, i);
				end));
			end
		end
	end

	DrawSide(FakeOffer1, TradeGUI.Container.Trade.Offer1.Container, 1);
	DrawSide(FakeOffer2, TradeGUI.Container.Trade.Offer2.Container, 2);
end

local function AddFakeItem(ItemName, DBType)
	local OfferList = (FakeAddSide == 1) and FakeOffer1 or FakeOffer2;

	-- если такой предмет уже лежит в оффере — просто увеличиваем количество
	for _,OfferTable in pairs(OfferList) do
		if OfferTable[1] == ItemName and OfferTable[3] == DBType then
			OfferTable[2] = (OfferTable[2] or 1) + 1;
			RenderFakeTrade();
			return;
		end
	end

	table.insert(OfferList, {ItemName, 1, DBType});
	RenderFakeTrade();
end

local function StartFakeTrade(Name)
	FakeModeActive = true;
	FakeTargetName = Name;
	FakeOffer1 = {};
	FakeOffer2 = {};

	for _,Con in pairs(Connections) do Con:disconnect() end;
	Connections = {};

	RequestFrame.Visible = false;
	TradeGUI.Enabled = true;
	TradeGUI.Container.Trade.Offer2.Username.Text = "(" .. Name .. ")";
	TradeGUI.Container.Trade.Offer1.Accepted.Visible = false;
	TradeGUI.Container.Trade.Offer2.Accepted.Visible = false;
	TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = false;
	TradeGUI.Container.Trade.Actions.Accept.Cooldown.Visible = false;

	RenderFakeTrade();
	UpdateInventory();
end

local function EndFakeTrade()
	FakeModeActive = false;
	FakeOffer1 = {};
	FakeOffer2 = {};
	for _,Con in pairs(FakeConnections) do Con:disconnect() end;
	FakeConnections = {};
	TradeGUI.Enabled = false;
end
----------------------------------------------------------------------

TradeEvents.DeclineTrade.OnClientEvent:connect(function()
	if FakeModeActive then return end;
	TradeGUI.Enabled = false;
end)



RequestFrame.Accepting.Accept.MouseButton1Click:connect(function()
	if FakeModeActive then
		StartFakeTrade(FakeTargetName);
	else
		TradeEvents.AcceptRequest:FireServer();
	end
end)

RequestFrame.Accepting.Decline.MouseButton1Click:connect(function()
	if FakeModeActive then
		RequestFrame.Visible = false;
	else
		TradeEvents.DeclineRequest:FireServer();
		RequestFrame.Visible = false;
	end
end)

TradeEvents.DeclineRequest.OnClientEvent:connect(function()
	RequestFrame.Visible = false;
end)

RequestFrame.Sending.Cancel.MouseButton1Click:connect(function()
	TradeEvents.CancelRequest:FireServer();
	RequestFrame.Visible = false;
end)

TradeEvents.CancelRequest.OnClientEvent:connect(function()
	RequestFrame.Visible = false;
end)

TradeGUI.Container.Trade.Actions.Accept.Cancel.ActionButton.MouseButton1Click:connect(function()
	    TradeGUI.Container.Trade.Offer1.Accepted.Visible = false;
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false;
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false;
	    TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = false;
		if FakeModeActive then
			TradeGUI.Container.Trade.Offer2.Accepted.Visible = false;
		else
			TradeEvents.CancelTrade:FireServer();
		end
end)


TradeEvents.CancelTrade.OnClientEvent:connect(function()
	if FakeModeActive then return end;
	TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = false;
end)


game:GetService("UserInputService").InputBegan:connect(function(Input)
	local B = Input.KeyCode;
	if B == Enum.KeyCode.DPadRight and MainGUI.Leaderboard.Inspect.Visible then
		if _G.MenuPlayer ~= game.Players.LocalPlayer then
			local IsBusy = TradeEvents.SendRequest:InvokeServer(_G.MenuPlayer);
			if not IsBusy then
				ShowRequest(_G.MenuPlayer.Name,false);
			end
		end;
	end
end)

function game.ReplicatedStorage.CheckClient.OnClientInvoke()
	return 5;
end;

MainGUI.Leaderboard.Inspect.Trade.MouseButton1Click:connect(function()
	MainGUI.Leaderboard.Inspect.Visible = false
	if _G.MenuPlayer ~= game.Players.LocalPlayer then
		local IsBusy = TradeEvents.SendRequest:InvokeServer(_G.MenuPlayer);
		if not IsBusy then
			ShowRequest(_G.MenuPlayer.Name,false);
		end
	end;
end)

function TradeEvents.SendRequest.OnClientInvoke(Player1)
	if _G.RequestsEnabled then
		ShowRequest(Player1.Name,true);
	end;
	return _G.RequestsEnabled;
end;


TradeEvents.UpdateTrade.OnClientEvent:connect(function(Trade)
	if FakeModeActive then return end;
	UpdateTrade(Trade);
end)

TradeEvents.StartTrade.OnClientEvent:connect(function()
	if FakeModeActive then return end;
	UpdateTrade();
end)

TradeEvents.AcceptTrade.OnClientEvent:connect(function(TradeComplete)
	if FakeModeActive then return end;
	if TradeComplete then
		TradeGUI.Container.Visible = false;
		TradeGUI.Processing.Visible = true;
		wait(2)
		TradeGUI.Enabled = false;
		TradeGUI.Container.Visible = true
		TradeGUI.Processing.Visible = false
	else
		TradeGUI.Container.Trade.Offer2.Accepted.Visible = true;
	end;
end)

TradeGUI.Container.Trade.Actions.Decline.ActionButton.MouseButton1Click:connect(function()
	if FakeModeActive then
		EndFakeTrade();
	else
		TradeEvents.DeclineTrade:FireServer();
	end
end)



local LastAccept = time();
TradeGUI.Container.Trade.Actions.Accept.ActionButton.MouseButton1Click:connect(function()
	if CooldownRunning == false and time()-LastAccept >=1 and not MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Visible then
		LastAccept = time();
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = true;
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = true;
	end;
end)

TradeGUI.Container.Trade.Actions.Accept.Confirm.ActionButton.MouseButton1Click:connect(function() 
	if CooldownRunning == false and time()-LastAccept >=1 and not MainGUI2.Trade.Container.Trade.Actions.Accept.Cooldown.Visible and TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible then
		LastAccept = time();
		MainGUI2.Trade.Container.Trade.Offer1.Accepted.Visible = true;
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false;
		TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false;
		TradeGUI.Container.Trade.Actions.Accept.Cancel.Active = true;
		TradeGUI.Container.Trade.Actions.Accept.Cancel.Visible = true;

		if FakeModeActive then
			task.delay(1, function()
				if not FakeModeActive then return end;
				TradeGUI.Container.Trade.Offer2.Accepted.Visible = true;
				task.delay(0.8, function()
					if not FakeModeActive then return end;
					TradeGUI.Container.Visible = false;
					TradeGUI.Processing.Visible = true;
					task.wait(2);
					EndFakeTrade();
					TradeGUI.Container.Visible = true;
					TradeGUI.Processing.Visible = false;
				end)
			end)
		else
			TradeEvents.AcceptTrade:FireServer();
		end
	end;
end)


local TradeStatus,Data = game.ReplicatedStorage.GetTradeStatus:InvokeServer();
if TradeStatus == "StartTrade" then
	UpdateTrade(Data);
elseif TradeStatus == "ShowRequest" then
	ShowRequest(Data,false);
elseif TradeStatus == "SendRequest" then
	ShowRequest(Data,true)
end




local RarityValue = {
	["Classic"] = 1;
	["Common"] = 2;
	["Uncommon"] = 3; 
	["Rare"] = 4;
	["Legendary"] = 5;
	["Godly"] = 6;
    ["GodIy"] = 6;
	["Victim"] = 7;
	["Giveaways"] = 8;
	["Ancient"] = 6.5;
	["Divine"] = 6.6;
	["Clown"] = 10;
	["Unique"] = 11;
	["Christmas"] = 1.6;
	["Halloween"] = 1.5;
};



function UpdateInventory()
	local SyncItems = GetSyncData("Item");
	local Pets = GetSyncData("Pets");

    InventoryFrame:ClearAllChildren();
	PetsFrame:ClearAllChildren();
	local InventoryTable = _G.PlayerData.Weapons;
	local Inventory = {};
	
	local PetTable = _G.PlayerData.Pets;
	local PetInventory = {};
	
	for ItemName,Amount in pairs(InventoryTable.Owned) do 
		table.insert(Inventory,{
			["ItemName"] = ItemName;
			["Amount"] = Amount;
		})
	end
	
	for ItemName,Amount in pairs(PetTable.Owned) do 
		table.insert(PetInventory,{
			["ItemName"] = ItemName;
			["Amount"] = Amount;
		})
	end


	
	table.sort(PetInventory,function(Item1,Item2)
		if RarityValue[Pets[Item1["ItemName"]]["Rarity"]] ~= RarityValue[Pets[Item2["ItemName"]]["Rarity"]] then
			return (RarityValue[Pets[Item1["ItemName"]]["Rarity"]] > RarityValue[Pets[Item2["ItemName"]]["Rarity"]]);
		else
			return (Item1["Amount"] > Item2["Amount"]);
		end
	end)
	
	table.sort(Inventory,function(Item1,Item2)
		if Item1["ItemName"] == "DefaultKnife" then
			return true;
		elseif Item2["ItemName"] == "DefaultKnife" then
			return false;
		elseif Item1["ItemName"] == "DefaultGun" then
			return true;
		elseif Item2["ItemName"] == "DefaultGun" then
			return false;
		end;
		
		if RarityValue[SyncItems[Item1["ItemName"]]["Rarity"]] ~= RarityValue[SyncItems[Item2["ItemName"]]["Rarity"]] then
			return (RarityValue[SyncItems[Item1["ItemName"]]["Rarity"]] > RarityValue[SyncItems[Item2["ItemName"]]["Rarity"]]);
		else
			return (Item1["Amount"] > Item2["Amount"]);
		end
	end)
	
	for _,iData in pairs(Inventory) do
		local ItemName = iData["ItemName"];
		local Amount = iData["Amount"];
		local CurrentItemData = GetSyncData("Item")[ItemName];

       local gridLayout = script.TradeGridLayout:Clone()
        gridLayout.Parent = InventoryFrame
		local NewSlot = script.Item:Clone();
		NewSlot.Parent = InventoryFrame
		NewSlot.Container.Icon.Image = CurrentItemData["Image"];
		NewSlot.ItemName.Label.Text = GetSyncData("Item")[ItemName]["ItemName"];
		NewSlot.Name = GetSyncData("Item")[ItemName]["ItemName"];
		NewSlot.ItemName.BackgroundColor3 = GetSyncData("Rarity")[CurrentItemData["Rarity"]];
		if CurrentItemData.Rarity == "Common" then 
			NewSlot.ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
        end
		if NewSlot.Name == "Blue Candy" or NewSlot.Name == "Blue Sugar" or NewSlot.Name == "Gold Sugar" or NewSlot.Name == "Gold Candy" or NewSlot.Name == "Silver Candy" or NewSlot.Name == "Silver Sugar" or NewSlot.Name == "Bronze Sugar" or NewSlot.Name == "Bronze Candy" or NewSlot.Name == "SharkSeeker" or NewSlot.Name == "LeafSeeker" or NewSlot.Name == "Blue Elderwood" or NewSlot.Name == "Silver Elderwood" or NewSlot.Name == "Gold Elderwood" or NewSlot.Name == "Bronze Elderwood" then
           NewSlot.Tags.Unique.PlayerName.Text = game.Players.LocalPlayer.Name .. "'s"
        end
        if CurrentItemData.Chroma ~= nil then
			NewSlot.Tags.Chroma.Visible = true
			--NewSlot.Name = "C" .. GetSyncData("Item")[ItemName]["ItemName"]
        end
		if CurrentItemData.YearTag ~= nil then
			NewSlot.Tags.Christmas.Visible = true
			NewSlot.Tags.Christmas.Year.Text = CurrentItemData.Year
		end
		if CurrentItemData.YearTagHW ~= nil then
			NewSlot.Tags.Halloween.Visible = true
			NewSlot.Tags.Halloween.Year.Text = CurrentItemData.Year
		end
		if Amount > 1 then
		NewSlot.Container.Amount.Text = "x" .. Amount;
        NewSlot.Visible = true;
		elseif Amount == 1 then
         NewSlot.Container.Amount.Text = "";
         NewSlot.Visible = true;
        end
	

		NewSlot.Container.Button.MouseButton1Click:connect(function()
			if FakeModeActive then
				AddFakeItem(ItemName,"Weapons");
			else
				TradeEvents.OfferItem:FireServer(ItemName,"Weapons");
			end
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false;
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false;
           
		end)
	end

	for _,iData in pairs(PetInventory) do
		local ItemName = iData["ItemName"];
		local Amount = iData["Amount"];
		local CurrentItemData = Pets[ItemName];

		local gridLayout = script.TradeGridLayout:Clone()
		gridLayout.Parent = PetsFrame
		local NewSlot = script.Item:Clone();
		NewSlot.Parent = PetsFrame;
		NewSlot.Container.Icon.Image = GetImage(CurrentItemData["Image"]);
		NewSlot.ItemName.Label.Text = Pets[ItemName].Name
		NewSlot.Name = Pets[ItemName].Name
		NewSlot.ItemName.BackgroundColor3 = GetSyncData("Rarity")[CurrentItemData["Rarity"]];
		if CurrentItemData.Rarity == "Common" then 
			NewSlot.ItemName.BackgroundColor3 = Color3.new(0.415686, 0.415686, 0.415686)
		end
		if CurrentItemData.Chroma ~= nil then
			NewSlot.Tags.Chroma.Visible = true
		end
		if Amount > 1 then
		NewSlot.Container.Amount.Text = "x" .. Amount;
        NewSlot.Visible = true;
		elseif Amount == 1 then
         NewSlot.Container.Amount.Text = "";
         NewSlot.Visible = true;
        end
		NewSlot.Container.Button.MouseButton1Click:connect(function()
			if FakeModeActive then
				AddFakeItem(ItemName,"Pets");
			else
				TradeEvents.OfferItem:FireServer(ItemName,"Pets");
			end
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Visible = false;
			TradeGUI.Container.Trade.Actions.Accept.Confirm.Active = false;
		end)
	end
end

local PetsButton = TradeGUI.Container.Items.Tabs.Pets.View;
local WeaponsButton = TradeGUI.Container.Items.Tabs.Weapons.View;

local RequestsFrame = MainGUI.Leaderboard.Container.ToggleRequests
if _G.RequestsEnabled == nil then
	_G.RequestsEnabled = true;
end

RequestsFrame.On.Visible = _G.RequestsEnabled;
RequestsFrame.Off.Visible = (not _G.RequestsEnabled);

RequestsFrame.On.MouseButton1Click:connect(function()
	RequestsFrame.On.Visible = false;
	RequestsFrame.Off.Visible = true;
	_G.RequestsEnabled = false;
	TradeEvents.DeclineRequest:FireServer();
	RequestFrame.Visible = false;
end)
RequestsFrame.Off.MouseButton1Click:connect(function()
	RequestsFrame.On.Visible = true;
	RequestsFrame.Off.Visible = false;
	_G.RequestsEnabled = true;
	TradeEvents.DeclineRequest:FireServer();
	RequestFrame.Visible = false;
end)



PetsButton.MouseButton1Click:connect(function()
	PetsButton.Parent.ViewBorder.Visible = true;
    PetsButton.Parent.DontView.Visible = false;
	WeaponsButton.Parent.DontView.Visible = true;
    WeaponsButton.Parent.ViewBorder.Visible = true;
	PetsFrame.Parent.Visible = true;
	InventoryFrame.Parent.Visible = false;
end)
WeaponsButton.MouseButton1Click:connect(function()
	WeaponsButton.Parent.ViewBorder.Visible = true;
    WeaponsButton.Parent.DontView.Visible = false;
    PetsButton.Parent.ViewBorder.Visible = true;
    PetsButton.Parent.DontView.Visible = true;
	PetsFrame.Parent.Visible = false;
	InventoryFrame.Parent.Visible = true;
end)


local searchBar = TradeGUI.Container.Items.Tabs.Search.Container.SearchText
local items = InventoryFrame.Parent

local scrollingframe=InventoryFrame.Parent
local searchbar= TradeGUI.Container.Items.Tabs.Search.Container.SearchText
function UpdateInputOfSearchText()
	local InputText=string.upper(searchbar.Text)
	for _,button in pairs(scrollingframe.Container:GetChildren())do
		if button:IsA("Frame")then
			if InputText==""or string.find(string.upper(button.Name),InputText)~=nil then
				button.Visible=true
				InventoryFrame.Parent.CanvasPosition = Vector2.new(0, 0);
			else
				button.Visible=false
				InventoryFrame.Parent.CanvasPosition = Vector2.new(0, 0);
			end
		end
	end
end
searchbar.Changed:Connect(UpdateInputOfSearchText)


local searchBar = TradeGUI.Container.Items.Tabs.Search.Container.SearchText
local items = InventoryFrame.Parent

local scrollingframe=PetsFrame.Parent
local searchbar= TradeGUI.Container.Items.Tabs.Search.Container.SearchText
function UpdateInputOfSearchTextPets()
	local InputText=string.upper(searchbar.Text)
	for _,button in pairs(scrollingframe.Container:GetChildren())do
		if button:IsA("Frame")then
			if InputText==""or string.find(string.upper(button.Name),InputText)~=nil then
				button.Visible=true
				PetsFrame.Parent.CanvasPosition = Vector2.new(0, 0);
			else
				button.Visible=false
				PetsFrame.Parent.CanvasPosition = Vector2.new(0, 0);
			end
		end
	end
end
UpdateInventory();

----------------------------------------------------------------------
-- ПАНЕЛЬ УПРАВЛЕНИЯ ФЕЙКОВЫМ ТРЕЙДОМ
-- Видна только тебе. Не отправляет ничего на сервер.
----------------------------------------------------------------------

local FakeTheme = {
	Panel   = Color3.fromRGB(32, 33, 41);
	PanelAlt= Color3.fromRGB(40, 42, 51);
	Accent  = Color3.fromRGB(88, 101, 242);
	Green   = Color3.fromRGB(87, 201, 122);
	Red     = Color3.fromRGB(220, 90, 90);
	Text    = Color3.fromRGB(235, 235, 240);
	SubText = Color3.fromRGB(160, 162, 175);
	Stroke  = Color3.fromRGB(55, 57, 68);
}

local FakeGui = Instance.new("ScreenGui");
FakeGui.Name = "FakeTradePanel";
FakeGui.ResetOnSpawn = false;
FakeGui.DisplayOrder = 50;
FakeGui.Parent = MainGUI2;

local Launcher = Instance.new("TextButton");
Launcher.Name = "Launcher";
Launcher.AnchorPoint = Vector2.new(1,1);
Launcher.Position = UDim2.new(1,-20,1,-20);
Launcher.Size = UDim2.new(0,50,0,50);
Launcher.BackgroundColor3 = FakeTheme.Accent;
Launcher.Text = "🔁";
Launcher.TextSize = 20;
Launcher.Font = Enum.Font.GothamBold;
Launcher.TextColor3 = Color3.new(1,1,1);
Launcher.AutoButtonColor = false;
Launcher.Parent = FakeGui;
Instance.new("UICorner", Launcher).CornerRadius = UDim.new(0,25);

local Panel = Instance.new("Frame");
Panel.Name = "Panel";
Panel.AnchorPoint = Vector2.new(1,1);
Panel.Position = UDim2.new(1,-20,1,-80);
Panel.Size = UDim2.new(0,260,0,168);
Panel.BackgroundColor3 = FakeTheme.Panel;
Panel.Visible = false;
Panel.Parent = FakeGui;
Instance.new("UICorner", Panel).CornerRadius = UDim.new(0,12);
local PanelStroke = Instance.new("UIStroke", Panel);
PanelStroke.Color = FakeTheme.Stroke;
local PanelPad = Instance.new("UIPadding", Panel);
PanelPad.PaddingTop = UDim.new(0,12);
PanelPad.PaddingBottom = UDim.new(0,12);
PanelPad.PaddingLeft = UDim.new(0,12);
PanelPad.PaddingRight = UDim.new(0,12);

local Title = Instance.new("TextLabel");
Title.BackgroundTransparency = 1;
Title.Size = UDim2.new(1,0,0,18);
Title.Text = "Фейковый трейд (только для тебя)";
Title.Font = Enum.Font.GothamBold;
Title.TextSize = 13;
Title.TextColor3 = FakeTheme.Text;
Title.TextXAlignment = Enum.TextXAlignment.Left;
Title.Parent = Panel;

local ModeButton = Instance.new("TextButton");
ModeButton.Position = UDim2.new(0,0,0,24);
ModeButton.Size = UDim2.new(1,0,0,30);
ModeButton.BackgroundColor3 = FakeTheme.Red;
ModeButton.Text = "Режим: ВЫКЛ";
ModeButton.Font = Enum.Font.GothamBold;
ModeButton.TextSize = 13;
ModeButton.TextColor3 = Color3.new(1,1,1);
ModeButton.AutoButtonColor = false;
ModeButton.Parent = Panel;
Instance.new("UICorner", ModeButton).CornerRadius = UDim.new(0,8);

local NickBox = Instance.new("TextBox");
NickBox.Position = UDim2.new(0,0,0,62);
NickBox.Size = UDim2.new(1,0,0,30);
NickBox.BackgroundColor3 = FakeTheme.PanelAlt;
NickBox.PlaceholderText = "Ник игрока...";
NickBox.PlaceholderColor3 = FakeTheme.SubText;
NickBox.Text = "";
NickBox.Font = Enum.Font.Gotham;
NickBox.TextSize = 13;
NickBox.TextColor3 = FakeTheme.Text;
NickBox.ClearTextOnFocus = false;
NickBox.Parent = Panel;
Instance.new("UICorner", NickBox).CornerRadius = UDim.new(0,8);
local NickPad = Instance.new("UIPadding", NickBox);
NickPad.PaddingLeft = UDim.new(0,8);

local CallButton = Instance.new("TextButton");
CallButton.Position = UDim2.new(0,0,0,100);
CallButton.Size = UDim2.new(1,0,0,30);
CallButton.BackgroundColor3 = FakeTheme.Accent;
CallButton.Text = "Прислать трейд";
CallButton.Font = Enum.Font.GothamBold;
CallButton.TextSize = 13;
CallButton.TextColor3 = Color3.new(1,1,1);
CallButton.AutoButtonColor = false;
CallButton.Parent = Panel;
Instance.new("UICorner", CallButton).CornerRadius = UDim.new(0,8);

local SideButton = Instance.new("TextButton");
SideButton.Position = UDim2.new(0,0,0,138);
SideButton.Size = UDim2.new(1,0,0,30);
SideButton.BackgroundColor3 = FakeTheme.PanelAlt;
SideButton.Text = "Кладу предметы: СЕБЕ";
SideButton.Font = Enum.Font.GothamBold;
SideButton.TextSize = 12;
SideButton.TextColor3 = FakeTheme.Text;
SideButton.AutoButtonColor = false;
SideButton.Parent = Panel;
Instance.new("UICorner", SideButton).CornerRadius = UDim.new(0,8);
local SideStroke = Instance.new("UIStroke", SideButton);
SideStroke.Color = FakeTheme.Stroke;

Launcher.MouseButton1Click:Connect(function()
	Panel.Visible = not Panel.Visible;
end)

ModeButton.MouseButton1Click:Connect(function()
	-- переключение доступно только когда фейковый трейд сейчас не открыт
	if TradeGUI.Enabled and FakeModeActive then
		return;
	end
	FakeModeActive = not FakeModeActive;
	if FakeModeActive then
		ModeButton.Text = "Режим: ВКЛ";
		ModeButton.BackgroundColor3 = FakeTheme.Green;
	else
		ModeButton.Text = "Режим: ВЫКЛ";
		ModeButton.BackgroundColor3 = FakeTheme.Red;
	end
end)

CallButton.MouseButton1Click:Connect(function()
	if not FakeModeActive then return end;
	local Name = NickBox.Text;
	if Name == nil or Name:gsub("%s","") == "" then return end;
	FakeTargetName = Name;
	Panel.Visible = false;
	ShowRequest(Name, true); -- true = показать окно "входящего" запроса с Accept/Decline
end)

SideButton.MouseButton1Click:Connect(function()
	if FakeAddSide == 1 then
		FakeAddSide = 2;
		SideButton.Text = "Кладу предметы: СОБЕСЕДНИКУ";
	else
		FakeAddSide = 1;
		SideButton.Text = "Кладу предметы: СЕБЕ";
	end
end)
----------------------------------------------------------------------
