THIS FILE IS FOR AGENTS TO UNDERSTAND SPECIFIC REQUIREMENTS FOR THIS PROJECT

# General Advice
- Module Scripts and simulating Object Oriented Programming with Metatables should be used whenever it is efficient to on this project.
- For the most part, functions, parameters, custom types, and important variables should have type annotations for increased readability and understanding.
- For unexpected behavior in functions, add a warn statement.
- Under NO CIRCUMSTANCES should you make any changes to ProfileService, as this is an external library for interfacing with Datastore. However whenever you are changing user data, you should always do it through ProfileService.

# Past Advice from Agents
## Animation and Position Logic Separation

When applying visual animations (like bobbing, floating, etc.) to objects that also have position-based logic:

**CRITICAL**: Always separate the "logical position" (where the object should be for game logic) from the "visual position" (where it's rendered with animations).

- **Problem**: If you read the model's current position (which includes animations) and use it for distance checks or movement logic, you create a feedback loop where the logic fights against the animation, causing jitter.

- **Solution**: 
  - Store a stable "base position" that represents the object's logical position (without animations)
  - Apply animations on top of the base position for visual rendering
  - Use the base position for all logic checks (distance calculations, movement decisions, etc.)
  - Only update the base position when the object actually moves to a new logical location

**Example Pattern**:
```lua
-- Store base position (logical position, no animations)
local basePosition = targetPosition

-- For logic checks, use basePosition
local distance = (targetPosition - basePosition).Magnitude

-- For visual rendering, apply animation to basePosition
local visualPosition = basePosition + Vector3.new(0, math.sin(time) * amplitude, 0)
model:PivotTo(CFrame.new(visualPosition) * rotation)
```

This prevents animations from interfering with position-based game logic.
