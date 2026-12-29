import Quickshell
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import QtQuick.Particles
import "."

// Rain, snow and thunderstorm drawn over each screen. Drops and flakes are
// GPU particles (QtQuick.Particles): their motion is evaluated in the vertex
// shader, so per frame the CPU only steps a few weather numbers. Lightning
// paints its bolt once per strike and then just fades it.
Variants {
    id: root
    required property var shell

    model: Quickshell.screens

    PanelWindow {
        id: weatherOverlay
        required property var modelData
        screen: modelData

        // A full-screen overlay animating at 60 fps still costs power, so it
        // pauses while unplugged unless an effect was forced via the override.
        visible: WeatherService.effectType !== "none"
            && (!UPower.onBattery || WeatherService.effectOverride !== "")

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        focusable: false
        mask: Region {}
        // Own namespace so the "quickshell" blur rule skips this full-screen layer.
        WlrLayershell.namespace: "weather"

        Item {
            id: effect
            anchors.fill: parent

            readonly property bool running: weatherOverlay.visible
            readonly property bool isSnow: WeatherService.effectType === "snow"
            readonly property bool isThunder: WeatherService.effectType === "thunder"
            readonly property bool isRain: isThunder || WeatherService.effectType === "rain"

            // Wind speeds are in px per 60 Hz tick; particle velocities are
            // these * 60 px/s.
            property real windTarget: 0
            property real globalWind: 0
            property real gustTarget: 0
            property real gustDecay: 0.96
            property real gust: 0
            readonly property real wind: globalWind + gust
            // How fast `gust` is changing, per second. Rain already in flight
            // feels gusts through a Gravity affector driven by this.
            property real gustAccel: 0
            // Running total of `wind` in px. Each snow layer is shifted by it
            // (scaled by depth), which blows every flake in flight at once.
            property real windDrift: 0

            property real intensity: 1
            property real intensityTarget: 1
            // Steps of 2% so emitters aren't reconfigured on every frame.
            readonly property real rateIntensity: Math.round(intensity * 50) / 50
            readonly property int dropCount: Math.max(100, Math.min(500, Math.round(300 * rateIntensity)))

            property bool flashing: false
            property int flashStages: 0
            property real darkness: 0
            readonly property real darknessTarget: !isThunder ? 0
                : flashing ? 0.02 : 0.06 + intensity * 0.03

            // Particle clocks are single-precision floats, so motion would get
            // steppy after many hours; effects are rebuilt now and then.
            property bool rebuilding: false

            function step(dt) {
                var k = Math.min(dt, 0.1) * 60;  // 60 Hz ticks since last frame
                if (k <= 0) return;

                windTarget = Math.max(-0.8, Math.min(0.8, windTarget + (Math.random() - 0.5) * 0.02 * Math.sqrt(k)));
                globalWind += (windTarget - globalWind) * (1 - Math.pow(0.995, k));

                gustTarget = Math.abs(gustTarget) > 0.01 ? gustTarget * Math.pow(gustDecay, k) : 0;
                var g = gust + (gustTarget - gust) * (1 - Math.exp(-k / 8));
                if (gustTarget === 0 && Math.abs(g) < 0.005) g = 0;
                var accel = (g - gust) * 60 / k;
                if (accel !== gustAccel) gustAccel = accel;
                if (g !== gust) gust = g;

                if (isSnow) windDrift += wind * k;
                if (Math.abs(intensityTarget - intensity) > 0.001)
                    intensity += (intensityTarget - intensity) * (1 - Math.pow(0.99, k));
                if (Math.abs(darknessTarget - darkness) > 0.0005)
                    darkness += (darknessTarget - darkness) * (1 - Math.pow(0.98, k));
            }

            function triggerLightning() {
                var startX = width * (0.2 + Math.random() * 0.6);
                var endX = startX + (Math.random() - 0.5) * 200;
                var endY = height * (0.5 + Math.random() * 0.4);
                var decay = 0.03 + Math.random() * 0.02;  // per tick, as before
                bolt.strike(generateBolt(startX, 0, endX, endY, 120, 0.4), 1000 / (60 * decay));

                flashStages = 1 + Math.floor(Math.random() * 3);
                flashing = true;
                startFlash(0.08 + Math.random() * 0.1);
            }

            // Each flash stage fades at 0.72 opacity/s.
            function startFlash(peak) {
                flashFade.stop();
                flash.opacity = peak;
                flashFade.duration = peak / 0.72 * 1000;
                flashFade.start();
            }

            function nextFlash() {
                if (--flashStages > 0) startFlash(0.04 + Math.random() * 0.08);
                else flashing = false;
            }

            function generateBolt(x1, y1, x2, y2, displacement, branchChance) {
                var segments = [];
                generateBoltSegments(segments, x1, y1, x2, y2, displacement, branchChance, 0);
                return segments;
            }

            function generateBoltSegments(segments, x1, y1, x2, y2, displacement, branchChance, depth) {
                if (displacement < 3 || depth > 5) {
                    segments.push({ x1: x1, y1: y1, x2: x2, y2: y2, branch: depth > 0 });
                    return;
                }
                var mx = (x1 + x2) / 2 + (Math.random() - 0.5) * displacement;
                var my = (y1 + y2) / 2 + (Math.random() - 0.5) * displacement * 0.3;
                generateBoltSegments(segments, x1, y1, mx, my, displacement / 2, branchChance, depth);
                generateBoltSegments(segments, mx, my, x2, y2, displacement / 2, branchChance, depth);

                if (depth < 3 && Math.random() < branchChance) {
                    var bx = mx + (Math.random() - 0.5) * displacement * 1.5;
                    var by = my + displacement * (0.5 + Math.random() * 0.8);
                    generateBoltSegments(segments, mx, my, bx, by, displacement / 3, branchChance * 0.5, depth + 1);
                }
            }

            FrameAnimation {
                running: effect.running
                onTriggered: effect.step(frameTime)
            }

            // Lightning strike timer
            Timer {
                running: effect.running && effect.isThunder
                repeat: true
                interval: 6000 + Math.random() * 18000
                onTriggered: {
                    effect.triggerLightning();
                    interval = 6000 + Math.random() * 18000;
                }
            }

            // Wind gust timer
            Timer {
                running: effect.running
                repeat: true
                interval: 4000 + Math.random() * 8000
                onTriggered: {
                    if (Math.random() < 0.4) {
                        var dir = Math.random() < 0.5 ? -1 : 1;
                        effect.gustTarget = dir * (1.5 + Math.random() * 3.0);
                        effect.gustDecay = 0.97 - Math.random() * 0.02;
                    }
                    interval = 4000 + Math.random() * 8000;
                }
            }

            // Rain intensity wave timer
            Timer {
                running: effect.running && !effect.isSnow
                repeat: true
                interval: 5000 + Math.random() * 10000
                onTriggered: {
                    effect.intensityTarget = 0.5 + Math.random() * 1.0;
                    interval = 5000 + Math.random() * 10000;
                }
            }

            // Rebuild timer (see `rebuilding`)
            Timer {
                running: effect.running
                repeat: true
                interval: 4 * 60 * 60 * 1000
                onTriggered: {
                    effect.rebuilding = true;
                    effect.rebuilding = false;
                }
            }

            // Ambient darkness for thunderstorms
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(10 / 255, 15 / 255, 30 / 255, 1)
                opacity: effect.darkness
                visible: opacity > 0.005
            }

            // Lightning flash
            Rectangle {
                id: flash
                anchors.fill: parent
                color: Qt.rgba(200 / 255, 220 / 255, 1, 1)
                opacity: 0
                visible: opacity > 0
            }

            NumberAnimation {
                id: flashFade
                target: flash
                property: "opacity"
                to: 0
                onFinished: effect.nextFlash()
            }

            // Lightning bolt: painted once per strike, sized to the bolt's
            // bounds, then faded out.
            Canvas {
                id: bolt
                property var segments: []
                opacity: 0
                visible: opacity > 0

                function strike(segs, duration) {
                    var minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
                    for (var i = 0; i < segs.length; i++) {
                        var s = segs[i];
                        minX = Math.min(minX, s.x1, s.x2);
                        maxX = Math.max(maxX, s.x1, s.x2);
                        minY = Math.min(minY, s.y1, s.y2);
                        maxY = Math.max(maxY, s.y1, s.y2);
                    }
                    var pad = 4;  // half the glow stroke, rounded up
                    x = Math.floor(minX) - pad;
                    y = Math.floor(minY) - pad;
                    width = Math.ceil(maxX) - x + pad;
                    height = Math.ceil(maxY) - y + pad;
                    segments = segs;
                    opacity = 1;
                    requestPaint();
                    boltFade.duration = duration;
                    boltFade.restart();
                }

                function strokeSegments(ctx, branches, lineWidth, style) {
                    ctx.lineWidth = lineWidth;
                    ctx.strokeStyle = style;
                    ctx.beginPath();
                    for (var i = 0; i < segments.length; i++) {
                        var s = segments[i];
                        if (s.branch === branches) {
                            ctx.moveTo(s.x1, s.y1);
                            ctx.lineTo(s.x2, s.y2);
                        }
                    }
                    ctx.stroke();
                }

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    ctx.clearRect(0, 0, width, height);
                    ctx.translate(-bolt.x, -bolt.y);
                    strokeSegments(ctx, false, 6, "rgba(180, 200, 255, 0.15)");  // glow
                    strokeSegments(ctx, false, 2, "rgba(220, 235, 255, 0.7)");   // core
                    strokeSegments(ctx, false, 0.8, "rgba(255, 255, 255, 1)");   // bright center
                    strokeSegments(ctx, true, 1, "rgba(200, 215, 255, 0.4)");    // branches
                }

                NumberAnimation {
                    id: boltFade
                    target: bolt
                    property: "opacity"
                    from: 1
                    to: 0
                }
            }

            Loader {
                anchors.fill: parent
                active: effect.running && effect.isRain && !effect.rebuilding
                sourceComponent: rainComponent
            }

            Loader {
                anchors.fill: parent
                active: effect.running && effect.isSnow && !effect.rebuilding
                sourceComponent: snowComponent
            }

            Component {
                id: rainComponent

                Item {
                    id: rain

                    // An ImageParticle only sets up each particle's colour,
                    // rotation and stretch once it has built its scene-graph
                    // nodes, a couple of frames in; anything emitted earlier
                    // (like the startTime prefill) is drawn white and square.
                    // Emitters wait for a few rendered frames, which still
                    // gets them the prefill since that runs on first emit.
                    property bool ready: false
                    property int frames: 0

                    Connections {
                        target: rain.ready ? null : rain.Window.window
                        function onFrameSwapped() { rain.ready = ++rain.frames >= 3; }
                    }

                    // Rain mist/spray along bottom
                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: parent.height * 0.06
                        opacity: 0.02 + effect.intensity * 0.02
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(180 / 255, 210 / 255, 1, 0) }
                            GradientStop { position: 0.5; color: Qt.rgba(180 / 255, 210 / 255, 1, 0.5) }
                            GradientStop { position: 1; color: Qt.rgba(180 / 255, 210 / 255, 1, 1) }
                        }
                    }

                    // Far, mid and near drops: smaller, slower, fainter and
                    // less wind-blown the further away they are. Emission
                    // keeps the old on-screen counts (300 at intensity 1,
                    // split 25/35/40) over a band wider than the screen, so
                    // slanted rain still reaches the edges.
                    Repeater {
                        model: [
                            { depth: 0.5, share: 0.25, wind: 0.3 },
                            { depth: 0.75, share: 0.35, wind: 0.6 },
                            { depth: 1.0, share: 0.4, wind: 1.0 }
                        ]

                        ParticleSystem {
                            id: rainLayer
                            required property var modelData
                            readonly property real depth: modelData.depth
                            width: rain.width
                            height: rain.height

                            ImageParticle {
                                anchors.fill: parent
                                source: "weather-drop.svg"
                                color: "#b4d2ff"
                                // Per-drop alpha spans 1:4 as before; opacity
                                // is the layer's peak, scaled for the sprite's
                                // soft profile.
                                alpha: 1
                                alphaVariation: 0.75
                                opacity: 0.13 * rainLayer.depth * rainLayer.depth
                                autoRotation: true
                                entryEffect: ImageParticle.None
                                // Streak width as a fraction of its length:
                                // ~2 px on an average drop of the layer.
                                xVector: PointDirection { x: 1 }
                                yVector: PointDirection { y: 0.1 / rainLayer.depth }
                            }

                            Emitter {
                                readonly property real fallSpeed: 840 * rainLayer.depth * effect.rateIntensity
                                enabled: rain.ready
                                x: -300
                                y: -100
                                width: rainLayer.width + 400
                                height: 60
                                emitRate: rainLayer.width <= 0 ? 0
                                    : rainLayer.modelData.share * effect.dropCount * fallSpeed
                                        / (rainLayer.height + 110) * width / rainLayer.width
                                // Long enough for the slowest drop to clear the screen.
                                lifeSpan: 1000 * (rainLayer.height + 150) / (fallSpeed * 8 / 14)
                                // Fixed pool, ~1.5x the most drops alive at peak
                                // intensity. Without it Qt sizes the pool from
                                // emitRate * lifeSpan, and briefly mismatched
                                // values while those update can grow it for good.
                                maximumEmitted: Math.ceil(rainLayer.modelData.share * 1500)
                                startTime: lifeSpan
                                size: 20 * rainLayer.depth
                                sizeVariation: 10 * rainLayer.depth
                                velocity: PointDirection {
                                    x: (2.5 * rainLayer.depth + effect.wind * rainLayer.modelData.wind) * 60
                                    xVariation: 60 * rainLayer.depth
                                    y: 840 * rainLayer.depth * effect.rateIntensity
                                    yVariation: 360 * rainLayer.depth * effect.rateIntensity
                                }
                            }

                            Gravity {
                                readonly property real push: effect.gustAccel * rainLayer.modelData.wind * 60
                                enabled: push !== 0
                                angle: push > 0 ? 0 : 180
                                magnitude: Math.abs(push)
                            }
                        }
                    }

                    // Splashes of 2-4 droplets at random points along the
                    // bottom, as often as 30% of near drops land.
                    ParticleSystem {
                        id: splashes
                        anchors.fill: parent

                        ImageParticle {
                            anchors.fill: parent
                            source: "weather-flake.svg"
                            color: "#b4d2ff"
                            alpha: 0.2
                        }

                        Emitter {
                            id: splashEmitter
                            enabled: false
                            maximumEmitted: 120
                            lifeSpan: 290
                            lifeSpanVariation: 125
                            size: 3
                            velocity: CumulativeDirection {
                                AngleDirection {
                                    angle: 270
                                    angleVariation: 54
                                    magnitude: 135
                                    magnitudeVariation: 75
                                }
                                PointDirection { x: (effect.globalWind + effect.gust * 0.5) * 60 }
                            }
                            acceleration: PointDirection { y: 360 }
                        }

                        Timer {
                            interval: 50
                            repeat: true
                            running: rain.ready
                            onTriggered: {
                                var perSecond = 0.3 * 0.4 * effect.dropCount * 840 * effect.rateIntensity
                                    / (splashes.height + 110);
                                var n = Math.floor(perSecond * interval / 1000 + Math.random());
                                for (var i = 0; i < n; i++) {
                                    splashEmitter.burst(2 + Math.floor(Math.random() * 3),
                                        Math.random() * splashes.width, splashes.height - 2);
                                }
                            }
                        }
                    }
                }
            }

            Component {
                id: snowComponent

                Item {
                    id: snow

                    // See `rain.ready`.
                    property bool ready: false
                    property int frames: 0

                    Connections {
                        target: snow.ready ? null : snow.Window.window
                        function onFrameSwapped() { snow.ready = ++snow.frames >= 3; }
                    }

                    Component.onCompleted: effect.windDrift = 0

                    // Far, mid and near flakes, 200 on screen split 30/40/30.
                    // Only the nearest layer has crystals (18% of its flakes).
                    Repeater {
                        model: [
                            { depth: 0.4, share: 0.3, wind: 0.3, crystals: 0 },
                            { depth: 0.7, share: 0.4, wind: 0.6, crystals: 0 },
                            { depth: 1.0, share: 0.3, wind: 1.0, crystals: 0.18 }
                        ]

                        ParticleSystem {
                            id: snowLayer
                            required property var modelData
                            readonly property real depth: modelData.depth
                            // Flakes fall at 12-60 px/s (times depth); this
                            // spawn rate keeps the layer's share on screen.
                            // The spawn band is twice the screen width so wind
                            // can carry flakes in from either side.
                            readonly property real rate: 200 * modelData.share * 2
                                / ((height + 25) * Math.log(5) / (48 * depth))
                            readonly property real lifeSpan: 1000 * (height + 40) / (12 * depth)

                            x: effect.windDrift * modelData.wind
                            width: snow.width
                            height: snow.height

                            ImageParticle {
                                anchors.fill: parent
                                groups: ["flake"]
                                source: "weather-flake.svg"
                                color: "white"
                                alpha: 1
                                alphaVariation: 0.7
                                opacity: 0.54 * snowLayer.depth
                                entryEffect: ImageParticle.None
                            }

                            ImageParticle {
                                anchors.fill: parent
                                groups: ["crystal"]
                                source: "weather-crystal.svg"
                                color: "white"
                                alpha: 1
                                alphaVariation: 0.7
                                opacity: 0.54 * snowLayer.depth
                                rotationVariation: 180
                                rotationVelocityVariation: 34
                                entryEffect: ImageParticle.None
                            }

                            Emitter {
                                group: "flake"
                                enabled: snow.ready
                                x: -snowLayer.x - snowLayer.width / 2
                                y: -30
                                width: snowLayer.width * 2
                                height: 30
                                emitRate: snowLayer.rate * (1 - snowLayer.modelData.crystals)
                                lifeSpan: snowLayer.lifeSpan
                                startTime: snowLayer.lifeSpan
                                // Fixed pool, ~1.3x the flakes alive (see rain).
                                maximumEmitted: Math.ceil(snowLayer.modelData.share * 1300
                                    * (1 - snowLayer.modelData.crystals))
                                size: 5.5 * snowLayer.depth
                                sizeVariation: 2.5 * snowLayer.depth
                                velocity: PointDirection {
                                    xVariation: 6
                                    y: 36 * snowLayer.depth
                                    yVariation: 24 * snowLayer.depth
                                }
                            }

                            Emitter {
                                group: "crystal"
                                enabled: snow.ready
                                x: -snowLayer.x - snowLayer.width / 2
                                y: -30
                                width: snowLayer.width * 2
                                height: 30
                                emitRate: snowLayer.rate * snowLayer.modelData.crystals
                                lifeSpan: snowLayer.lifeSpan
                                startTime: snowLayer.lifeSpan
                                maximumEmitted: Math.ceil(snowLayer.modelData.share * 1300
                                    * snowLayer.modelData.crystals)
                                size: 8.7
                                sizeVariation: 2
                                velocity: PointDirection {
                                    xVariation: 6
                                    y: 36 * snowLayer.depth
                                    yVariation: 24 * snowLayer.depth
                                }
                            }

                            // Flutter: each flake's sideways speed wanders
                            // within ±40 px/s.
                            Wander {
                                affectedParameter: Wander.Velocity
                                xVariance: 40
                                pace: 300
                            }
                        }
                    }

                    // Snow accumulation along the bottom
                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        visible: height > 1
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 0) }
                            GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, 0.03) }
                            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 0.08) }
                        }

                        NumberAnimation on height {
                            from: 0
                            to: 30
                            duration: 250 * 1000
                        }
                    }
                }
            }
        }
    }
}
