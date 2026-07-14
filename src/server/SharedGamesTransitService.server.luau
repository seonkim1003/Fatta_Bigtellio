--!strict

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local GigiDialogue = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GigiDialogue"))
local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local remotes = Remotes.get()

local TRANSIT_NAME = "MemoryLaneTransit"
local LAYOUT_VERSION = 3
local CART_SPEED = 6
local END_PAUSE_SECONDS = 3
local TELEPORT_COOLDOWN_SECONDS = 2
local PLAY_AGAIN_COOLDOWN_SECONDS = 5
local MEMORY_TOUR_RIDING_ATTRIBUTE = "MemoryTourRiding"

local CYAN = Color3.fromRGB(75, 225, 255)
local NAVY = Color3.fromRGB(31, 43, 75)
local GOLD = Color3.fromRGB(255, 190, 65)
local CREAM = Color3.fromRGB(255, 238, 201)
local RED = Color3.fromRGB(222, 65, 75)

type PartOptions = {
    color: Color3?,
    material: Enum.Material?,
    canCollide: boolean?,
    transparency: number?,
}

local world = workspace:WaitForChild("World")
local grass = world:FindFirstChild("Grassplate", true)
assert(grass and grass:IsA("BasePart"), "World.Grassplate is required for memory-lane transit")

local sharedGames = world:WaitForChild("SharedGamesQuadrant")
local chudQuadrant = world:WaitForChild("FatChudWallQuadrant")
local classroom = world:WaitForChild("FourthChunkClassroom")
world:WaitForChild("BirthdayFinale")
local previous = world:FindFirstChild(TRANSIT_NAME)
if previous then
    previous:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = TRANSIT_NAME
folder:SetAttribute("LayoutVersion", LAYOUT_VERSION)
folder:SetAttribute("CartSpeedStudsPerSecond", CART_SPEED)
folder:SetAttribute("RequiresGigiQuest", true)
folder.Parent = world

local quadrantSize = math.min(grass.Size.X, grass.Size.Z) / 2
local floorY = grass.Size.Y / 2
local pathX = quadrantSize / 2

local function at(x: number, y: number, z: number): CFrame
    return grass.CFrame * CFrame.new(x, floorY + y, z)
end

local function part(
    parent: Instance,
    name: string,
    size: Vector3,
    cframe: CFrame,
    options: PartOptions?
): Part
    local item = Instance.new("Part")
    item.Name = name
    item.Size = size
    item.CFrame = cframe
    item.Anchored = true
    item.CanCollide = if options and options.canCollide ~= nil then options.canCollide else true
    item.CanTouch = false
    item.CanQuery = item.CanCollide
    item.Color = if options and options.color then options.color else CREAM
    item.Material = if options and options.material
        then options.material
        else Enum.Material.SmoothPlastic
    item.Transparency = if options and options.transparency then options.transparency else 0
    item.Parent = parent
    return item
end

local function addText(facePart: BasePart, face: Enum.NormalId, text: string)
    local surface = Instance.new("SurfaceGui")
    surface.Name = "TransitLabel"
    surface.Face = face
    surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    surface.PixelsPerStud = 32
    surface.LightInfluence = 0
    surface.AlwaysOnTop = false
    surface.Parent = facePart

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = NAVY
    label.TextScaled = true
    label.TextWrapped = true
    label.Font = Enum.Font.GothamBold
    label.Parent = surface
end

local function makePortal(
    name: string,
    cframe: CFrame,
    actionText: string,
    objectText: string
): (Model, ProximityPrompt)
    local model = Instance.new("Model")
    model.Name = name
    model.Parent = folder

    part(model, "PortalPad", Vector3.new(18, 1, 14), cframe, {
        color = NAVY,
        material = Enum.Material.Metal,
        canCollide = false,
    })
    local glow =
        part(model, "PortalGlow", Vector3.new(14, 0.5, 10), cframe * CFrame.new(0, 0.76, 0), {
            color = CYAN,
            material = Enum.Material.SmoothPlastic,
            canCollide = false,
            transparency = 0.12,
        })
    local sign = part(model, "PortalSign", Vector3.new(22, 5, 0.8), cframe * CFrame.new(0, 7, 6), {
        color = GOLD,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
    })
    addText(sign, Enum.NormalId.Front, objectText)
    addText(sign, Enum.NormalId.Back, objectText)

    for side = -1, 1, 2 do
        part(
            model,
            "PortalPillar",
            Vector3.new(2, 14, 2),
            cframe * CFrame.new(side * 7, 7, 0),
            { color = CYAN, material = Enum.Material.SmoothPlastic, canCollide = false }
        )
    end

    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "MemoryLaneTeleportPrompt"
    prompt.ActionText = actionText
    prompt.ObjectText = objectText
    prompt.HoldDuration = 0.5
    prompt.MaxActivationDistance = 12
    prompt.RequiresLineOfSight = false
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
    prompt.Parent = glow
    return model, prompt
end

local ramboDisplay = world:WaitForChild("RamboDisplay")
local ramboBounds = ramboDisplay:GetBoundingBox()
local ramboLocal = grass.CFrame:PointToObjectSpace(ramboBounds.Position)
local sourceCFrame = at(ramboLocal.X, 1.6, ramboLocal.Z - 28)
local _, sourcePrompt =
    makePortal("RamboQuestPortal", sourceCFrame, "Enter Memory Lane", "MOVE TO NEXT STAGE")

local arrivalZ = -quadrantSize * 0.94
local arrivalCFrame = at(pathX, 1.6, arrivalZ)
local _, arrivalPrompt = makePortal("MemoryLaneArrival", arrivalCFrame, "Arrival", "MEMORY LANE")
arrivalPrompt.Enabled = false

local arrivalMarker =
    part(folder, "ArrivalMarker", Vector3.new(8, 0.5, 8), at(pathX, 1, arrivalZ + 14), {
        color = CYAN,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
        transparency = 1,
    })

local lastTeleport: { [Player]: number } = {}
local lastPlayAgain: { [Player]: number } = {}
sourcePrompt.Triggered:Connect(function(player: Player)
    if player:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) ~= true then
        return
    end

    local now = os.clock()
    if now - (lastTeleport[player] or 0) < TELEPORT_COOLDOWN_SECONDS then
        return
    end

    local character = player.Character
    local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    if
        not character
        or not humanoid
        or humanoid.Health <= 0
        or not root
        or not root:IsA("BasePart")
    then
        return
    end

    lastTeleport[player] = now
    character:PivotTo(arrivalMarker.CFrame * CFrame.new(0, 4, 0))
end)

remotes.MemoryFinalePlayAgain.OnServerEvent:Connect(function(player: Player)
    local now = os.clock()
    if now - (lastPlayAgain[player] or 0) < PLAY_AGAIN_COOLDOWN_SECONDS then
        return
    end
    if player:GetAttribute(GigiDialogue.QUEST_COMPLETE_ATTRIBUTE) ~= true then
        return
    end

    local character = player.Character
    local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
    local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
    local finale = world:FindFirstChild("BirthdayFinale")
    local board = if finale then finale:FindFirstChild("FinalMessageBoard") else nil
    if
        not character
        or not humanoid
        or humanoid.Health <= 0
        or not root
        or not root:IsA("BasePart")
        or not board
        or not board:IsA("BasePart")
        or (root.Position - board.Position).Magnitude > quadrantSize * 0.6
    then
        return
    end

    lastPlayAgain[player] = now
    player:SetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE, false)
    task.spawn(function()
        player:LoadCharacterAsync()
    end)
end)

local cart = Instance.new("Model")
cart.Name = "MemoryTourCart"
cart:SetAttribute("Rideable", true)
cart:SetAttribute("SpeedStudsPerSecond", CART_SPEED)
cart.Parent = folder

local cartStartZ = -quadrantSize * 0.87
local cartEndZ = -quadrantSize * 0.11
local chassis = part(cart, "Chassis", Vector3.new(20, 2, 13), at(pathX, 3, cartStartZ), {
    color = RED,
    material = Enum.Material.Metal,
})
cart.PrimaryPart = chassis

local tourSeats: { Seat } = {}
for row = -1, 1 do
    local seat = Instance.new("Seat")
    seat.Name = if row < 0 then "TourSeatFront" else "TourSeatBack"
    seat.Size = Vector3.new(7, 1.5, 4)
    seat.CFrame = at(pathX, 4.75, cartStartZ + row * 3.4) * CFrame.Angles(0, math.pi, 0)
    seat.Anchored = true
    seat.CanCollide = true
    seat.Color = CREAM
    seat.Material = Enum.Material.SmoothPlastic
    seat.Parent = cart
    table.insert(tourSeats, seat)
end

for side = -1, 1, 2 do
    for endOffset = -1, 1, 2 do
        local wheel = part(
            cart,
            "CartWheel",
            Vector3.new(2.5, 5, 5),
            at(pathX + side * 10, 2.5, cartStartZ + endOffset * 4),
            { color = NAVY, material = Enum.Material.Metal, canCollide = false }
        )
        wheel.Shape = Enum.PartType.Cylinder
        wheel.CFrame *= CFrame.Angles(0, 0, math.rad(90))
    end
end

local cartBanner =
    part(cart, "TourBanner", Vector3.new(18, 4, 0.8), at(pathX, 10, cartStartZ - 6.5), {
        color = CREAM,
        material = Enum.Material.SmoothPlastic,
        canCollide = false,
    })
addText(cartBanner, Enum.NormalId.Front, "SLOW MEMORY TOUR")
addText(cartBanner, Enum.NormalId.Back, "HOP ON!")

type TourRoute = {
    name: string,
    startCFrame: CFrame,
    endCFrame: CFrame,
}

type TourDialogueLine = {
    progress: number,
    speaker: string,
    text: string,
}

type TourCameraFocus = {
    progress: number,
    target: Instance,
    duration: number,
}

local classroomMinX = -quadrantSize + 5
local classroomMaxX = -5
local classroomMinZ = 5
local classroomMaxZ = quadrantSize / 2 - 5
local classroomDepth = classroomMaxZ - classroomMinZ
local classroomEntranceZ = classroomMinZ + classroomDepth * 0.86
local quadrantThreeYaw = CFrame.Angles(0, math.rad(180), 0)
local classroomYaw = CFrame.Angles(0, math.rad(-90), 0)

local routes: { TourRoute } = {
    {
        name = "SharedGames",
        startCFrame = at(pathX, 3, cartStartZ),
        endCFrame = at(pathX, 3, cartEndZ),
    },
    {
        name = "QuadrantThreePhotos",
        startCFrame = at(-quadrantSize / 2, 3, -quadrantSize * 0.11) * quadrantThreeYaw,
        endCFrame = at(-quadrantSize / 2, 3, -quadrantSize * 0.89) * quadrantThreeYaw,
    },
    {
        name = "Classroom",
        startCFrame = at(classroomMaxX - 10, 3, classroomEntranceZ) * classroomYaw,
        endCFrame = at(classroomMinX + 12, 3, classroomEntranceZ) * classroomYaw,
    },
}

local dialogueByRoute: { [number]: { TourDialogueLine } } = {
    [1] = {
        {
            progress = 0.08,
            speaker = "Rambo",
            text = "Gigi, remember? These are all the games Isaac and Bella played together.",
        },
        {
            progress = 0.34,
            speaker = "Gigi",
            text = "Oh my gosh, yeah! I heard Isaac had such a fun time playing them with Bella.",
        },
        {
            progress = 0.67,
            speaker = "Rambo",
            text = "Every little game became a big memory when they played it together.",
        },
    },
    [2] = {
        {
            progress = 0.12,
            speaker = "Gigi",
            text = "Look at all these pictures! Bella made every moment camera-worthy.",
        },
        {
            progress = 0.5,
            speaker = "Rambo",
            text = "Even the silly ones.",
        },
        {
            progress = 0.68,
            speaker = "Gigi",
            text = "Especially the silly ones! Those are always the best.",
        },
    },
    [3] = {
        {
            progress = 0.1,
            speaker = "Gigi",
            text = "And this classroom... I bet Isaac and Bella learned how to make each other laugh here.",
        },
        {
            progress = 0.46,
            speaker = "Rambo",
            text = "Best lesson there is.",
        },
        {
            progress = 0.72,
            speaker = "Gigi",
            text = "Rambo, do you think she knows how loved she is?",
        },
        {
            progress = 0.9,
            speaker = "Rambo",
            text = "She will now. One last stop.",
        },
    },
}

local cameraFocusByRoute: { [number]: { TourCameraFocus } } = {
    [1] = {},
    [2] = {},
    [3] = {},
}

local function addCameraFocus(
    route: number,
    progress: number,
    parent: Instance,
    childName: string,
    duration: number
)
    local target = parent:FindFirstChild(childName)
    if target then
        table.insert(cameraFocusByRoute[route], {
            progress = progress,
            target = target,
            duration = duration,
        })
    end
end

-- The games route runs from the fourth row toward the first row.
addCameraFocus(1, 0.05, sharedGames, "Roblox", 2.3)
addCameraFocus(1, 0.15, sharedGames, "ConnectFour", 2.3)
addCameraFocus(1, 0.29, sharedGames, "MurderersVsSheriffs", 2.3)
addCameraFocus(1, 0.39, sharedGames, "Pool", 2.3)
addCameraFocus(1, 0.54, sharedGames, "KeyboardEscape", 2.3)
addCameraFocus(1, 0.64, sharedGames, "MurderMystery", 2.3)
addCameraFocus(1, 0.79, sharedGames, "AnimalHospital", 2.3)
addCameraFocus(1, 0.89, sharedGames, "CleanTheSupermarket", 2.3)

for index, progress in { 0.12, 0.31, 0.5, 0.69, 0.88 } do
    addCameraFocus(2, progress, chudQuadrant, string.format("ChudWall_%02d", index), 3)
end

addCameraFocus(3, 0.12, classroom, "StudentDesk_04_06", 2.8)
addCameraFocus(3, 0.34, classroom, "TeacherStation", 2.8)
addCameraFocus(3, 0.58, classroom, "ClassLibrary", 2.8)
addCameraFocus(3, 0.8, classroom, "ReadingCorner", 2.8)

local finalMessageDestination = at(-quadrantSize / 2, 5, quadrantSize / 2 + 18)
    * CFrame.Angles(0, math.rad(180), 0)

local distance = 0
local pauseRemaining = 0
local tripActive = false
local resetting = false
local routeIndex = 1
local activePassengers: { Player } = {}
local nextDialogueIndex = 1
local nextCameraFocusIndex = 1
type AttachedDog = {
    model: Model,
    originalParent: Instance,
}
local attachedDogs: { AttachedDog } = {}
local routeLength = (
    routes[routeIndex].endCFrame.Position - routes[routeIndex].startCFrame.Position
).Magnitude

local function hasRider(): boolean
    for _, seat in tourSeats do
        if seat.Occupant then
            return true
        end
    end
    return false
end

local function rememberBoardingPlayers()
    table.clear(activePassengers)
    for _, seat in tourSeats do
        local humanoid = seat.Occupant
        local character = if humanoid then humanoid.Parent else nil
        local player = if character and character:IsA("Model")
            then Players:GetPlayerFromCharacter(character)
            else nil
        if player then
            table.insert(activePassengers, player)
        end
    end
end

local function findFollower(folderName: string, player: Player): Model?
    local followerFolder = world:FindFirstChild(folderName)
    if not followerFolder then
        return nil
    end
    for _, child in followerFolder:GetChildren() do
        if child:IsA("Model") and child:GetAttribute("OwnerUserId") == player.UserId then
            return child
        end
    end
    return nil
end

local function attachDog(model: Model, side: number)
    local originalParent = model.Parent
    if not originalParent then
        return
    end

    for _, descendant in model:GetDescendants() do
        if descendant:IsA("Animator") then
            for _, track in descendant:GetPlayingAnimationTracks() do
                track:Stop(0.15)
            end
        elseif descendant:IsA("BasePart") then
            descendant.CanCollide = false
            descendant.CanTouch = false
            descendant.CanQuery = false
            descendant.Massless = true
        end
    end

    local pivot = model:GetPivot()
    local bounds, size = model:GetBoundingBox()
    local pivotToBounds = pivot:ToObjectSpace(bounds)
    model.Parent = cart
    local targetBounds = cart:GetPivot()
        * CFrame.new(side * 7.2, chassis.Size.Y / 2 + size.Y / 2 + 0.25, -3.4)
        * CFrame.Angles(0, math.rad(180), 0)
    model:PivotTo(targetBounds * pivotToBounds:Inverse())
    table.insert(attachedDogs, {
        model = model,
        originalParent = originalParent,
    })
end

local function attachDogsToCart()
    if #attachedDogs > 0 or #activePassengers == 0 then
        return
    end

    for _, player in activePassengers do
        player:SetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE, true)
    end

    local owner = activePassengers[1]
    local rambo = findFollower("RamboFollowers", owner)
    local gigi = findFollower("GigiFollowers", owner)
    if rambo then
        attachDog(rambo, -1)
    end
    if gigi then
        attachDog(gigi, 1)
    end
end

local function detachDogsFromCart()
    for _, attached in attachedDogs do
        if attached.model.Parent then
            attached.model.Parent = attached.originalParent
        end
    end
    table.clear(attachedDogs)

    for _, player in activePassengers do
        if player.Parent then
            player:SetAttribute(MEMORY_TOUR_RIDING_ATTRIBUTE, false)
        end
    end
end

local function teleportCart(target: CFrame)
    local previousPivot = cart:GetPivot()
    local riderOffsets: { { character: Model, offset: CFrame } } = {}
    for _, seat in tourSeats do
        local humanoid = seat.Occupant
        local character = if humanoid then humanoid.Parent else nil
        if character and character:IsA("Model") then
            table.insert(riderOffsets, {
                character = character,
                offset = previousPivot:ToObjectSpace(character:GetPivot()),
            })
        end
    end

    cart:PivotTo(target)
    for _, rider in riderOffsets do
        if rider.character.Parent then
            rider.character:PivotTo(target * rider.offset)
        end
    end
end

local function sendDialogueThrough(progress: number)
    local lines = dialogueByRoute[routeIndex]
    if not lines then
        return
    end

    while nextDialogueIndex <= #lines do
        local line = lines[nextDialogueIndex]
        if progress < line.progress then
            break
        end

        for _, player in activePassengers do
            if player.Parent then
                remotes.MemoryTourDialogue:FireClient(player, {
                    speaker = line.speaker,
                    text = line.text,
                })
            end
        end
        nextDialogueIndex += 1
    end
end

local function sendCameraFocusThrough(progress: number)
    local focuses = cameraFocusByRoute[routeIndex]
    if not focuses then
        return
    end

    while nextCameraFocusIndex <= #focuses do
        local focus = focuses[nextCameraFocusIndex]
        if progress < focus.progress then
            break
        end
        for _, player in activePassengers do
            if player.Parent and focus.target.Parent then
                remotes.MemoryTourCameraFocus:FireClient(player, focus.target, focus.duration)
            end
        end
        nextCameraFocusIndex += 1
    end
end

local function sendRidersToFinalMessage()
    detachDogsFromCart()
    local passengers: { Player } = {}
    local included: { [Player]: boolean } = {}

    local function includePlayer(player: Player?)
        if player and not included[player] then
            included[player] = true
            table.insert(passengers, player)
        end
    end

    -- Read the seats at arrival and merge them with the players remembered at
    -- departure. Either source can briefly be stale while anchored seats move.
    for _, seat in tourSeats do
        local humanoid = seat.Occupant
        local character = if humanoid then humanoid.Parent else nil
        includePlayer(
            if character and character:IsA("Model")
                then Players:GetPlayerFromCharacter(character)
                else nil
        )
    end
    for _, player in activePassengers do
        includePlayer(player)
    end

    for _, seat in tourSeats do
        local humanoid = seat.Occupant
        if humanoid then
            humanoid.Sit = false
        end
    end
    for _, descendant in cart:GetDescendants() do
        if descendant.Name == "SeatWeld" then
            descendant:Destroy()
        end
    end

    for _, player in passengers do
        local character = player.Character
        local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
        if character and humanoid and humanoid.Health > 0 then
            for _, descendant in character:GetDescendants() do
                if descendant.Name == "SeatWeld" then
                    descendant:Destroy()
                end
            end
            humanoid.Sit = false
            humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
            local root = character:FindFirstChild("HumanoidRootPart")
            if root and root:IsA("BasePart") then
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end

    local function placePassengersAtFinale()
        for index, player in passengers do
            local character = player.Character
            local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
            if character and humanoid and humanoid.Health > 0 then
                character:PivotTo(finalMessageDestination * CFrame.new((index - 1) * 5, 0, 0))
            end
        end
    end

    resetting = true
    placePassengersAtFinale()
    task.delay(0.25, function()
        if not cart.Parent then
            return
        end

        -- Reset only after Roblox has processed the forced unseat. Reapply the
        -- finale position afterward as a final guard against a delayed weld.
        cart:PivotTo(routes[1].startCFrame)
        routeIndex = 1
        distance = 0
        routeLength = (routes[1].endCFrame.Position - routes[1].startCFrame.Position).Magnitude
        nextDialogueIndex = 1
        nextCameraFocusIndex = 1
        cart:SetAttribute("TourStage", routes[1].name)
        placePassengersAtFinale()
        for _, player in passengers do
            if player.Parent then
                remotes.MemoryFinaleReveal:FireClient(player)
            end
        end
        table.clear(activePassengers)
        resetting = false
    end)
end

local function beginRoute(index: number)
    routeIndex = index
    local route = routes[routeIndex]
    distance = 0
    routeLength = (route.endCFrame.Position - route.startCFrame.Position).Magnitude
    nextDialogueIndex = 1
    nextCameraFocusIndex = 1
    teleportCart(route.startCFrame)
    cart:SetAttribute("TourStage", route.name)
end

RunService.Heartbeat:Connect(function(deltaTime: number)
    if not cart.Parent or resetting then
        return
    end

    -- Stay parked at the initial endpoint until a player actually sits down.
    -- Once a trip begins, its three route stages run continuously.
    if not tripActive then
        if not hasRider() then
            return
        end
        rememberBoardingPlayers()
        attachDogsToCart()
        tripActive = true
        pauseRemaining = END_PAUSE_SECONDS
        return
    end

    if pauseRemaining > 0 then
        pauseRemaining = math.max(0, pauseRemaining - deltaTime)
        return
    end

    local route = routes[routeIndex]
    distance += CART_SPEED * deltaTime
    local progress = if routeLength > 0 then math.min(distance / routeLength, 1) else 1
    sendDialogueThrough(progress)
    sendCameraFocusThrough(progress)
    if distance >= routeLength then
        distance = routeLength
        teleportCart(route.endCFrame)

        if routeIndex < #routes then
            beginRoute(routeIndex + 1)
            pauseRemaining = END_PAUSE_SECONDS
        else
            tripActive = false
            pauseRemaining = 0
            sendRidersToFinalMessage()
        end
        return
    end

    local alpha = if routeLength > 0 then distance / routeLength else 0
    teleportCart(route.startCFrame:Lerp(route.endCFrame, alpha))
end)

beginRoute(1)
sharedGames:SetAttribute("HasMemoryTour", true)
