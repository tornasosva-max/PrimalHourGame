-- LangEs (v154): the Spanish lines for client/UI/Lang.
--   Exact     English line -> Spanish line. ALL-CAPS English lines also match their all-caps form.
--   Swaps     touch-screen wording -> PC wording (the PC line is the key), then back in Spanish.
--   Patterns  lines with numbers or names in them. T() translates a piece, Up() makes it ALL CAPS.
-- To add a line: copy the English exactly as it shows in the game (spaces and punctuation too).
-- Kid-friendly Spanish ("tú"), short words. Dino and item names stay in English.

local Exact = {
	["GOOD MORNING!"] = "¡BUENOS DÍAS!", ["The scary dinos go to sleep."] = "Los dinos feroces se van a dormir.",
	["DAY TIME!"] = "¡ES DE DÍA!", ["Go and explore!"] = "¡Sal a explorar!", ["ALMOST NIGHT!"] = "¡CASI DE NOCHE!", ["Go home or get ready!"] = "¡Vuelve a casa o prepárate!",
	["NIGHT TIME!"] = "¡ES DE NOCHE!", ["Big scary dinos! More coins!"] = "¡Dinos feroces! ¡Más monedas!", ["BLOOD MOON!"] = "¡LUNA DE SANGRE!",
	["Super scary dinos! Double coins!"] = "¡Dinos súper feroces! ¡Monedas dobles!", ["Everyone who helped gets a prize!"] = "¡Premio para todos los que ayudaron!",
	["PARTS"] = "PIEZAS", ["FAR AWAY"] = "MUY LEJOS",
	-- v168: be a dino
	["BE A T-REX!"] = "¡SÉ UN T-REX!", ["BE A"] = "SÉ UN", ["YES! ROAR!"] = "¡SÍ! ¡GRRR!", ["not now"] = "ahora no", ["TRY IT!"] = "¡PRUEBA!",
	["YOU ARE A T-REX!"] = "¡ERES UN T-REX!", ["BITE THEM ALL!"] = "¡MUÉRDELOS A TODOS!", ["THAT WAS AWESOME!"] = "¡ESO FUE GENIAL!",
	["WANT MORE?"] = "¿QUIERES MÁS?", ["BEAT DINOS"] = "VENCE DINOS", ["GET DNA"] = "CONSIGUE ADN", ["BE A DINO!"] = "¡SÉ UN DINO!", ["I WANT ONE!"] = "¡QUIERO UNO!",
	["CHOMP!"] = "¡ÑAM!", ["SLASH!"] = "¡ZAS!", ["BONK!"] = "¡PUM!", ["WHACK!"] = "¡PLAF!", ["WHOOSH!"] = "¡FIUUU!", ["ROOOAR!"] = "¡GRRROAR!", ["AWOOO!"] = "¡AUUU!",
	["BOOM!"] = "¡BUM!", ["CRUNCH!"] = "¡CRAC!", ["CHARGE!"] = "¡A LA CARGA!", ["ZOOM!"] = "¡ZUM!", ["JUMP!"] = "¡SALTO!", ["DIVE!"] = "¡EN PICADA!", ["KABOOM!"] = "¡CATAPUM!",
	["GOTCHA!"] = "¡TE TENGO!", ["PTOOEY!"] = "¡PUAJ!", ["SPLAT!"] = "¡CHOF!", ["FWOOOSH!"] = "¡FUUUSH!", ["SHIELD!"] = "¡ESCUDO!", ["POOF!"] = "¡PUF!", ["HEAL!"] = "¡A CURAR!",
	["MISS!"] = "¡FALLO!", ["HUNGRY! BITE!"] = "¡HAMBRE! ¡MUERDE!", ["TURN HUMAN"] = "SER HUMANO", ["HUMAN"] = "HUMANO", ["EVOLVE"] = "MEJORAR", ["GOOD"] = "BUENO", ["BAD"] = "MALO",
	["BITE"] = "MORDER", ["ROAR"] = "RUGIR", ["TAIL SWEEP"] = "COLAZO", ["MEGA BITE"] = "MEGA MORDIDA",
	["TOOLS"] = "COSAS", ["KEYS"] = "TECLAS", ["MORE KEYS"] = "MÁS TECLAS", ["LESS"] = "MENOS", ["DRIVING"] = "CONDUCIR", ["BUTTONS"] = "BOTONES",
	["NOT YET"] = "AÚN NO", ["PLAY!"] = "¡JUGAR!", ["CLASS"] = "CLASE", ["GEAR"] = "EQUIPO", ["TABLET"] = "TABLETA", ["JOBS"] = "TAREAS",
	["EMPTY NEST"] = "NIDO VACÍO", ["WEARING"] = "PUESTO", ["YOURS"] = "TUYO", ["TRADER"] = "COMERCIANTE", ["LEAVE"] = "SALIR", ["STOP"] = "PARAR",
	["NEED MORE COINS?"] = "¿MÁS MONEDAS?", ["COINS EARNED"] = "MONEDAS GANADAS", ["SELL FOSSILS, KEEP AMBER"] = "VENDER FÓSILES, GUARDAR ÁMBAR",
	["Sell your stuff for coins!"] = "¡Vende tus cosas por monedas!", ["KEEP"] = "GUARDAR",
	["New prize tomorrow!"] = "¡Mañana hay otro premio!",
	-- Skills (v166) ------------------------------------------------------------------------------------
	["SKILLS"] = "TALENTOS", ["POWERS"] = "PODERES", ["UPGRADE!"] = "¡MEJORAR!", ["MAX!"] = "¡MÁXIMO!",
	["GET THIS CLASS"] = "CONSIGUE ESTA CLASE", ["USE THIS CLASS"] = "USAR ESTA CLASE", ["USE THIS ONE"] = "USAR ESTA",
	["DO THE TOP ONES FIRST"] = "PRIMERO LOS DE ARRIBA", ["RANK UP FOR POINTS"] = "SUBE DE RANGO PARA PUNTOS", ["1 POINT!"] = "¡1 PUNTO!",
	["All weapons hit harder"] = "Todas las armas pegan más", ["Guns hit harder"] = "Las armas de fuego pegan más", ["Melee hits harder"] = "Los golpes pegan más",
	["Weak spots hurt more"] = "Los puntos débiles duelen más", ["Long shots hit harder"] = "Los tiros lejanos pegan más", ["Fire hits harder"] = "El fuego quema más",
	["Giant dinos take more damage"] = "Los dinos gigantes reciben más daño", ["Sneaky hits hurt more"] = "Los golpes sorpresa duelen más", ["Pets hit harder"] = "Las mascotas pegan más",
	["Dinos fall asleep faster"] = "Los dinos se duermen antes", ["More coins from dinos"] = "Más monedas de los dinos", ["More coins for catching"] = "Más monedas por capturar",
	["Your class ranks up faster"] = "Tu clase sube más rápido", ["More amber"] = "Más ámbar", ["More health"] = "Más vida", ["Heal by yourself"] = "Te curas solo",
	["Dinos hurt you less"] = "Los dinos te hacen menos daño", ["Run faster"] = "Corre más rápido", ["Run for longer"] = "Corre más tiempo", ["Catch your breath faster"] = "Recupera el aliento antes",
	["Pick friends up faster"] = "Levanta a tus amigos antes", ["More time for friends to save you"] = "Más tiempo para que te salven", ["Gadgets are ready sooner"] = "Los aparatos se recargan antes",
	["Your scanner sees farther"] = "Tu escáner ve más lejos", ["Dinos notice you later"] = "Los dinos te ven más tarde", ["Bandages heal more"] = "Las vendas curan más",
	["Turrets hit harder"] = "Las torretas pegan más", ["Your Ultimate fills up faster"] = "Tu Definitiva se llena antes",
	["Lava can't burn you!"] = "¡La lava no te quema!", ["Catch small dinos as pets!"] = "¡Captura dinos pequeños como mascotas!", ["Beating dinos heals you"] = "Vencer dinos te cura",
	-- Rides (v166)
	["Follow the arrow."] = "Sigue la flecha.", ["Follow the arrow to your ride!"] = "¡Sigue la flecha hasta tu vehículo!", ["Your ride is here! Hop in!"] = "¡Tu vehículo está aquí! ¡Súbete!",
	["YOUR BIKE"] = "TU MOTO", ["YOUR JEEP"] = "TU JEEP", ["YOUR BOAT"] = "TU BOTE", ["YOUR TRUCK"] = "TU CAMIÓN",
	["GET IN YOUR BIKE!"] = "¡SUBE A TU MOTO!", ["GET IN YOUR JEEP!"] = "¡SUBE A TU JEEP!", ["GET IN YOUR BOAT!"] = "¡SUBE A TU BOTE!", ["GET IN YOUR TRUCK!"] = "¡SUBE A TU CAMIÓN!",
	["GRAB THE TREASURE!"] = "¡AGARRA EL TESORO!", ["Drive into it!"] = "¡Pásale por encima!", ["TREASURE"] = "TESORO", ["TREASURE!"] = "¡TESORO!", ["GOLD TREASURE!"] = "¡TESORO DE ORO!",
	-- HUD ------------------------------------------------------------------------------------------
	["STORE"] = "TIENDA",
	["MAP"] = "MAPA",
	["CLASSES"] = "CLASES",
	["ITEMS"] = "OBJETOS",
	["QUESTS"] = "MISIONES",
	["PETS"] = "MASCOTAS",
	["CRATE"] = "CAJA",
	["FREE!"] = "¡GRATIS!",
	["BAG"] = "BOLSA",
	["UTILITY"] = "EXTRA",
	["+ ADD"] = "+ AÑADIR",
	["AMBER"] = "ÁMBAR",
	["COINS"] = "MONEDAS",
	["FOSSILS"] = "FÓSILES",
	["SHARDS"] = "FRAGMENTOS",
	["BACKPACK"] = "MOCHILA",
	["EXPLORER"] = "EXPLORADOR",
	["RANGER"] = "GUARDABOSQUES",
	["PHOTO"] = "FOTO",
	["MENU"] = "MENÚ",
	["ADMIN"] = "ADMIN",
	["NO ULTIMATE YET"] = "SIN DEFINITIVA", ["TOP ONES FIRST"] = "PRIMERO LOS DE ARRIBA",
	["Run"] = "Correr", ["Shoot"] = "Disparar", ["Aim"] = "Apuntar", ["Pick a weapon"] = "Elegir arma", ["Special shot"] = "Disparo especial",
	["Throw"] = "Lanzar", ["Heal"] = "Curarse", ["Use things"] = "Usar cosas", ["Switch side"] = "Cambiar lado", ["Take a photo"] = "Tomar foto",
	["Tablet"] = "Tableta", ["Hide the UI"] = "Ocultar botones", ["Free the mouse"] = "Soltar el ratón", ["Hide this"] = "Ocultar esto",
	["Go / stop"] = "Avanzar / frenar", ["Turn"] = "Girar", ["Honk"] = "Bocina", ["Flip it back over"] = "Darle la vuelta",
	["DAY"] = "DÍA",
	["NIGHT"] = "NOCHE",
	["DUSK"] = "ATARDECER",
	["DAWN"] = "AMANECER",
	["BLOOD MOON"] = "LUNA DE SANGRE",
	["BAG FULL! SELL AT A TRADER"] = "¡BOLSA LLENA! VENDE EN UN COMERCIANTE",
	["FULL! GO SELL"] = "¡LLENA! VE A VENDER",
	["OPEN!"] = "¡ABRIR!",
	["YOUR BAG"] = "TU BOLSA",
	["ON"] = "SÍ",
	["OFF"] = "NO",
	["MUTED"] = "SILENCIO",
	-- phone buttons
	["FIRE"] = "DISPARA",
	["AIM"] = "APUNTA",
	["JUMP"] = "SALTA",
	["RELOAD"] = "RECARGA",
	["SPRINT"] = "CORRE",
	["TAP"] = "TOCA",
	["HOLD"] = "MANTÉN",
	["USE"] = "USAR",
	["HEAL"] = "CURAR",
	["THROW"] = "LANZAR",
	["SWING"] = "GOLPEAR",
	["MINE"] = "MINAR",
	["CAST"] = "LANZAR",
	["REEL"] = "RECOGER",
	["DROP"] = "SOLTAR",
	["EXIT"] = "SALIR",
	["GIVE UP"] = "RENDIRSE",
	["READY!"] = "¡LISTO!",
	["CAPTURE"] = "CAPTURAR",

	-- Tutorial -------------------------------------------------------------------------------------
	["OPEN THE GATE & HEAD OUT"] = "ABRE LA PUERTA Y SAL",
	["SHOOT A DINOSAUR"] = "DISPARA A UN DINOSAURIO",
	["MINE AMBER"] = "MINA ÁMBAR",
	["SELL YOUR AMBER"] = "VENDE TU ÁMBAR",
	["CRAFT SOMETHING"] = "FABRICA ALGO",
	["SPEND YOUR COINS"] = "GASTA TUS MONEDAS",
	["BECOME A DINOSAUR"] = "CONVIÉRTETE EN DINOSAURIO",
	["GATE"] = "PUERTA",
	["DINO"] = "DINO",
	["TRADER"] = "COMERCIANTE",
	["CRAFTING"] = "FABRICAR",
	["ARMORY"] = "ARMERÍA",
	["GENE LAB"] = "LAB. GENÉTICO",
	["The gate is open. Go outside!"] = "La puerta está abierta. ¡Sal!",
	["Go to the gate and press [E]."] = "Ve a la puerta y pulsa [E].",
	["Go to the gate and tap the button."] = "Ve a la puerta y toca el botón.",
	["Follow the arrow. Tap FIRE to shoot!"] = "Sigue la flecha. ¡Toca DISPARA!",
	["Follow the arrow. [Left-click] to shoot!"] = "Sigue la flecha. ¡[Clic izquierdo] para disparar!",
	["Go to the orange crystal, press [E] and hit the targets!"] = "¡Ve al cristal naranja, pulsa [E] y dale a los objetivos!",
	["Go to the orange crystal, tap MINE and hit the targets!"] = "¡Ve al cristal naranja, toca MINAR y dale a los objetivos!",
	["Take it to the trader and press [E] to sell it."] = "Llévalo al comerciante y pulsa [E] para venderlo.",
	["Take it to the trader and tap the button to sell it."] = "Llévalo al comerciante y toca el botón para venderlo.",
	["Go to the Crafting Station, press [E] and make a Bandage."] = "Ve a la Estación de Fabricación, pulsa [E] y haz una Venda.",
	["Go to the Crafting Station, tap the button and make a Bandage."] = "Ve a la Estación de Fabricación, toca el botón y haz una Venda.",
	["Go to the ARMORY and press [E] to buy a better weapon!"] = "¡Ve a la ARMERÍA y pulsa [E] para comprar un arma mejor!",
	["Go to the ARMORY and tap the button to buy a better weapon!"] = "¡Ve a la ARMERÍA y toca el botón para comprar un arma mejor!",
	["Go upstairs to the GENE LAB and press [E]."] = "Sube al LAB. GENÉTICO y pulsa [E].",
	["Go upstairs to the GENE LAB and tap the button."] = "Sube al LAB. GENÉTICO y toca el botón.",
	["SKIP"] = "SALTAR",
	["HIDE"] = "OCULTAR",
	["SHOW"] = "MOSTRAR",
	["HIDE UI [U]"] = "OCULTAR [U]",
	["SHOW UI [U]"] = "MOSTRAR [U]",
	["Hide / show the UI"] = "Ocultar / mostrar la interfaz",
	["SKIP GOAL"] = "SALTAR META",
	["+ JOURNEY"] = "+ VIAJE",
	["TRAINING COMPLETE"] = "ENTRENAMIENTO COMPLETO",
	-- welcome / ready cards
	["WELCOME, RANGER"] = "¡BIENVENIDO, GUARDABOSQUES!",
	["You're stuck in a valley full of dinosaurs!"] = "¡Estás atrapado en un valle lleno de dinosaurios!",
	["HUNT"] = "CAZA",
	["Shoot dinos. Earn Coins!"] = "Dispara a los dinos. ¡Gana monedas!",
	["SELL & CRAFT"] = "VENDE Y FABRICA",
	["Sell amber at the base. Craft cool gear."] = "Vende ámbar en la base. Fabrica equipo genial.",
	["UPGRADE & EVOLVE"] = "MEJORA Y EVOLUCIONA",
	["Buy better weapons. Become a dino!"] = "Compra mejores armas. ¡Conviértete en dino!",
	["LET'S GO"] = "¡VAMOS!",
	["skip the tutorial"] = "saltar el tutorial",
	["YOU'RE READY"] = "¡ESTÁS LISTO!",
	["Now follow your Journey!"] = "¡Ahora sigue tu Viaje!",
	["FOLLOW THE JOURNEY"] = "SIGUE EL VIAJE",
	["Your next goal is in the corner. Follow the arrow!"] = "Tu próxima meta está en la esquina. ¡Sigue la flecha!",
	["LEVEL UP"] = "SUBE DE NIVEL",
	["New levels open new places and new gear."] = "Cada nivel nuevo abre lugares y equipo nuevos.",
	["NIGHT FALLS"] = "CAE LA NOCHE",
	["Big dinos and a boss come out. Team up!"] = "Salen dinos grandes y un jefe. ¡Haz equipo!",

	-- Journey --------------------------------------------------------------------------------------
	["THE JUNGLE"] = "LA JUNGLA",
	["SHIPWRECK BAY"] = "BAHÍA NAUFRAGIO",
	["CANDY LAND"] = "TIERRA DULCE",
	["THE TOY BOX"] = "LA CAJA DE JUGUETES",
	["TOY BOX"] = "CAJA DE JUGUETES",
	["THE ICE AGE"] = "LA ERA DE HIELO",
	["ICE AGE"] = "ERA DE HIELO",
	["THE MAGMA FIELDS"] = "LOS CAMPOS DE MAGMA",
	["MAGMA FIELDS"] = "CAMPOS DE MAGMA",
	["LEGEND OF THE VALLEY"] = "LEYENDA DEL VALLE",
	["THE LAST STRETCH"] = "LA RECTA FINAL",
	["JUNGLE"] = "JUNGLA",
	["HUNT 3 JUNGLE DINOS"] = "CAZA 3 DINOS DE LA JUNGLA",
	["Bigger dinos pay more!"] = "¡Los dinos más grandes dan más!",
	["FIND THE BROKEN CLOCKTOWER"] = "ENCUENTRA LA TORRE DEL RELOJ ROTA",
	["Follow the arrow for big XP!"] = "¡Sigue la flecha y gana mucha XP!",
	["EXPLORE MOSSY HOLLOW"] = "EXPLORA LA CUEVA MUSGOSA",
	["A cave right by the base. Walk in!"] = "Una cueva junto a la base. ¡Entra!",
	["MINE 5 ORE VEINS"] = "MINA 5 VETAS",
	["Find shiny ore in a cave and press [E]!"] = "¡Busca mineral brillante en una cueva y pulsa [E]!",
	["SURVIVE A NIGHT"] = "SOBREVIVE UNA NOCHE",
	["Big dinos, more XP! Scared? Stay near the base."] = "¡Dinos grandes, más XP! ¿Miedo? Quédate cerca de la base.",
	["Shipwreck Bay opens at Level 3."] = "Bahía Naufragio se abre en el Nivel 3.",
	["CROSS INTO SHIPWRECK BAY"] = "ENTRA EN BAHÍA NAUFRAGIO",
	["The bridge is open. Cross over!"] = "El puente está abierto. ¡Cruza!",
	["GET A FISHING ROD"] = "CONSIGUE UNA CAÑA",
	["Buy a Reed Rod at the Fishing Hut."] = "Compra una Caña de Junco en la Cabaña de Pesca.",
	["CATCH 3 FISH"] = "PESCA 3 PECES",
	["Throw your line in the water and wait for a bite!"] = "¡Lanza tu caña al agua y espera a que piquen!",
	["FIND SKULL ROCK"] = "ENCUENTRA LA ROCA CALAVERA",
	["Find the giant skull. Follow the arrow!"] = "Busca la calavera gigante. ¡Sigue la flecha!",
	["EXPLORE THE DROWNED GROTTO"] = "EXPLORA LA GRUTA HUNDIDA",
	["Sapphires grow in this sea cave!"] = "¡En esta cueva marina crecen zafiros!",
	["Candy Land opens at Level 6."] = "Tierra Dulce se abre en el Nivel 6.",
	["CROSS INTO CANDY LAND"] = "ENTRA EN TIERRA DULCE",
	["The Candy Land bridge is open!"] = "¡El puente de Tierra Dulce está abierto!",
	["FIND THE SODA GEYSER"] = "ENCUENTRA EL GÉISER DE REFRESCO",
	["Follow the fizz!"] = "¡Sigue las burbujas!",
	["DIG UP A FOSSIL"] = "DESENTIERRA UN FÓSIL",
	["Find bones in the ground and press [E]!"] = "¡Busca huesos en el suelo y pulsa [E]!",
	["CAPTURE A DINO"] = "CAPTURA UN DINO",
	["Put a dino to sleep, then hold [E] next to it!"] = "¡Duerme a un dino y mantén [E] a su lado!",
	["EXPLORE GUMDROP CAVERNS"] = "EXPLORA LAS CAVERNAS DE GOMINOLA",
	["A sweet cave on the east coast, full of Amethyst."] = "Una cueva dulce en la costa este, llena de Amatista.",
	["The Toy Box opens at Level 10."] = "La Caja de Juguetes se abre en el Nivel 10.",
	["CROSS INTO THE TOY BOX"] = "ENTRA EN LA CAJA DE JUGUETES",
	["Go through the giant toy arch!"] = "¡Pasa por el arco de juguete gigante!",
	["FIND THE TOY CASTLE"] = "ENCUENTRA EL CASTILLO DE JUGUETE",
	["Follow the marker to the castle."] = "Sigue la marca hasta el castillo.",
	["HUNT 10 TOY BOX DINOS"] = "CAZA 10 DINOS DE LA CAJA DE JUGUETES",
	["Toy Box dinos are tougher, and they pay much more."] = "Los dinos de la Caja de Juguetes son más duros y dan mucho más.",
	["EXPLORE THE TOY CHEST VAULTS"] = "EXPLORA LOS BAÚLES DE JUGUETES",
	["A cave on the west coast of the Toy Box."] = "Una cueva en la costa oeste de la Caja de Juguetes.",
	["BEAT A CAVE ELDER"] = "DERROTA A UN ANCIANO DE CUEVA",
	["Beat the giant boss deep in a cave. Bring friends!"] = "Derrota al jefe gigante de una cueva. ¡Lleva amigos!",
	["The Ice Age opens at Level 15."] = "La Era de Hielo se abre en el Nivel 15.",
	["CROSS INTO THE ICE AGE"] = "ENTRA EN LA ERA DE HIELO",
	["Bundle up! The Ice Age bridge is open."] = "¡Abrígate! El puente de la Era de Hielo está abierto.",
	["FIND THE MAMMOTH GRAVEYARD"] = "ENCUENTRA EL CEMENTERIO DE MAMUTS",
	["Giant tusks in the snow. Follow the marker."] = "Colmillos gigantes en la nieve. Sigue la marca.",
	["EXPLORE FROSTBITE CAVERNS"] = "EXPLORA LAS CAVERNAS HELADAS",
	["Sunstone grows deep in this icy cave."] = "En esta cueva helada crece Piedra Solar.",
	["MINE 10 VEINS IN FROSTBITE"] = "MINA 10 VETAS EN LAS CAVERNAS HELADAS",
	["Make a better pick at the Pickaxe Stand."] = "Haz un pico mejor en el Puesto de Picos.",
	["HUNT 15 ICE AGE DINOS"] = "CAZA 15 DINOS DE LA ERA DE HIELO",
	["Woolly, frosty and dangerous. Team up if you can!"] = "Peludos, helados y peligrosos. ¡Haz equipo si puedes!",
	["The Magma Fields open at Level 20."] = "Los Campos de Magma se abren en el Nivel 20.",
	["CROSS INTO THE MAGMA FIELDS"] = "ENTRA EN LOS CAMPOS DE MAGMA",
	["The hottest place of all. Good luck!"] = "El lugar más caliente. ¡Buena suerte!",
	["FIND THE LAVA LAKE LOOKOUT"] = "ENCUENTRA EL MIRADOR DEL LAGO DE LAVA",
	["Climb to the top of the volcano!"] = "¡Sube a la cima del volcán!",
	["EXPLORE THE MAGMA DEPTHS"] = "EXPLORA LAS PROFUNDIDADES DE MAGMA",
	["The deepest cave of all!"] = "¡La cueva más profunda de todas!",
	["CATCH 3 LAVA FISH"] = "PESCA 3 PECES DE LAVA",
	["Fish at the Lava Dock. You need an Obsidian Rod!"] = "Pesca en el Muelle de Lava. ¡Necesitas una Caña de Obsidiana!",
	["HELP BEAT A NIGHT BOSS"] = "AYUDA A DERROTAR A UN JEFE NOCTURNO",
	["Beat a Magma boss at night. Something will crack open..."] = "Derrota a un jefe de Magma de noche. Algo se abrirá...",
	["Keep going! The best gear is close."] = "¡Sigue así! El mejor equipo está cerca.",
	["FIND THE FRACTURE"] = "ENCUENTRA LA FRACTURA",
	["Beat a Magma boss to open the crack in time."] = "Derrota a un jefe de Magma para abrir la grieta.",
	["HUNT 50 DINOS"] = "CAZA 50 DINOS",
	["Anywhere you like. Night hunts give x1.75 XP!"] = "Donde quieras. ¡Cazar de noche da x1.75 XP!",
	["MINE 30 ORE VEINS"] = "MINA 30 VETAS",
	["Any cave works!"] = "¡Sirve cualquier cueva!",
	["CATCH 20 FISH"] = "PESCA 20 PECES",
	["Water or lava. Rare fish sell for a fortune."] = "Agua o lava. Los peces raros valen una fortuna.",
	["Ten more levels to the top."] = "Diez niveles más hasta la cima.",
	["HUNT 100 DINOS"] = "CAZA 100 DINOS",
	["A true Legend has hunted them all."] = "Una verdadera Leyenda los ha cazado a todos.",
	["BEAT 3 CAVE ELDERS"] = "DERROTA A 3 ANCIANOS DE CUEVA",
	["Cave bosses come back after 10 minutes."] = "Los jefes de cueva vuelven en 10 minutos.",
	["HELP BEAT 3 NIGHT BOSSES"] = "AYUDA A DERROTAR 3 JEFES NOCTURNOS",
	["Follow the red marker at night. Team up!"] = "Sigue la marca roja de noche. ¡Haz equipo!",
	["Almost there!"] = "¡Ya casi!",
	["Max level! Then you can REBIRTH!"] = "¡Nivel máximo! ¡Luego puedes RENACER!",
	["It's night! Hide in the base, or hunt for extra XP."] = "¡Es de noche! Escóndete en la base, o caza para ganar más XP.",
	-- level tips
	["Hunt at night: XP x1.75!"] = "Caza de noche: ¡XP x1.75!",
	["A Blood Moon doubles all XP."] = "Una Luna de Sangre duplica toda la XP.",
	["Mining and fishing give XP too."] = "Minar y pescar también dan XP.",
	["Find landmarks, caves and Field Logs for big XP."] = "Encuentra lugares famosos, cuevas y Diarios de Campo para ganar mucha XP.",
	["Daily Contracts pay 400 XP each."] = "Los Contratos Diarios dan 400 XP cada uno.",
	["Help beat a night boss for thousands of XP."] = "Ayuda a derrotar a un jefe nocturno para ganar miles de XP.",
	-- map markers
	["LANDMARK"] = "LUGAR",
	["CAVE"] = "CUEVA",
	["ORE"] = "MINERAL",
	["FOSSIL"] = "FÓSIL",
	["BASE"] = "BASE",
	["FISHING HUT"] = "CABAÑA DE PESCA",
	["LAVA DOCK"] = "MUELLE DE LAVA",
	["PICKAXE STAND"] = "PUESTO DE PICOS",
	["CAPTURE IT!"] = "¡CAPTÚRALO!",
	["SING TO SLEEP"] = "DUÉRMELO",
	-- capture guide
	["1 of 3: Take out your LULLABY CONCH. It's in your BAG."] = "1 de 3: Saca tu CARACOLA DE CUNA. Está en tu BOLSA.",
	["2 of 3: Play it at a dino until it falls ASLEEP."] = "2 de 3: Tócala frente a un dino hasta que se DUERMA.",
	["3 of 3: It's ASLEEP! Run up and HOLD [E] next to it!"] = "3 de 3: ¡Está DORMIDO! ¡Corre y MANTÉN [E] a su lado!",
	["3 of 3: It's ASLEEP! Run up and HOLD the CAPTURE button!"] = "3 de 3: ¡Está DORMIDO! ¡Corre y MANTÉN el botón CAPTURAR!",

	-- Death / downed ---------------------------------------------------------------------------------
	["KNOCKED OUT!"] = "¡NOQUEADO!",
	["You ran out of health!"] = "¡Te quedaste sin vida!",
	["DOWNED!"] = "¡CAÍDO!",
	["Crawl to a friend! Hold GIVE UP to respawn."] = "¡Arrástrate hacia un amigo! Mantén RENDIRSE para volver.",
	["Crawl to a friend! Hold [X] to give up."] = "¡Arrástrate hacia un amigo! Mantén [X] para rendirte.",
	["Your bag dropped where you fell. Go get it back!"] = "Tu bolsa se cayó donde caíste. ¡Ve a recuperarla!",
	["You dropped your bag! Go get it!"] = "¡Se te cayó la bolsa! ¡Ve por ella!",
	["Hit it a few times, then step back!"] = "¡Pégale unas veces y aléjate!",
	["Back away and it calms down!"] = "¡Aléjate y se calmará!",
	["These come in packs. Stay with friends!"] = "Van en manada. ¡Quédate con amigos!",
	["Get a stronger weapon at the ARMORY!"] = "¡Consigue un arma más fuerte en la ARMERÍA!",
	["Bring friends and shoot its HEAD!"] = "¡Lleva amigos y dispara a la CABEZA!",
	["Use a Bandage to heal!"] = "¡Usa una Venda para curarte!",
	["Upgrade your gun at the ARMORY in the base!"] = "¡Mejora tu arma en la ARMERÍA de la base!",
	["Aim for the HEAD or HORNS for CRITICAL hits!"] = "¡Apunta a la CABEZA o los CUERNOS para golpes CRÍTICOS!",
	["Aim for the HEAD for CRITICAL hits (x2 damage)!"] = "¡Apunta a la CABEZA para golpes CRÍTICOS (x2 de daño)!",

	-- Daily rewards / gifts / crate -----------------------------------------------------------------
	["DAILY REWARDS"] = "PREMIOS DIARIOS",
	["Log in every day for bigger and bigger prizes!"] = "¡Entra cada día para ganar premios cada vez más grandes!",
	["TODAY"] = "HOY",
	["COINS!"] = "¡MONEDAS!",
	["HEALS"] = "CURAS",
	["BOMBS"] = "BOMBAS",
	["MORE COINS!"] = "¡MÁS MONEDAS!",
	["SUPER CHEST"] = "SÚPER COFRE",
	["LEVEL UP!"] = "¡SUBES DE NIVEL!",
	["NEW PLACE OPEN!"] = "¡NUEVO LUGAR ABIERTO!",
	["NEW STUFF IN THE SHOPS!"] = "¡COSAS NUEVAS EN LAS TIENDAS!",
	["Go explore!"] = "¡Ve a explorar!",
	["CLAIM ME!"] = "¡RECLÁMAME!",
	["SOON"] = "PRONTO",
	["NEW!"] = "¡NUEVO!",
	["WOW!"] = "¡GUAU!",
	["BIG PRIZE"] = "GRAN PREMIO",
	["Come back every day for bigger prizes!"] = "¡Vuelve cada día y gana premios más grandes!",
	["FREE CRATE!"] = "¡CAJA GRATIS!",
	["FREE CRATE"] = "CAJA GRATIS",
	["FREE REWARDS!"] = "¡PREMIOS GRATIS!",
	["Keep playing to open them all!"] = "¡Sigue jugando para abrirlos todos!",
	["PLAYTIME GIFTS"] = "REGALOS POR JUGAR",
	["GIFTS"] = "REGALOS",
	["CLAIM!"] = "¡ABRIR!",
	["BIG!"] = "¡GRANDE!",
	["1 HOUR"] = "1 HORA",
	["Opening..."] = "Abriendo...",
	["A free crate every 4 hours, even while you're away!"] = "¡Una caja gratis cada 4 horas, aunque no estés jugando!",
	["You already opened this one!"] = "¡Ya abriste este!",
	["Keep playing to open it!"] = "¡Sigue jugando para abrirlo!",
	["Your FREE CRATE is ready! Tap GIFTS on the left."] = "¡Tu CAJA GRATIS está lista! Toca REGALOS a la izquierda.",
	["Your FREE CRATE is ready! Tap GIFTS at the top."] = "¡Tu CAJA GRATIS está lista! Toca REGALOS arriba.",
	["OPEN IT!"] = "¡ÁBRELA!",
	["MAYBE AN EGG!"] = "¡QUIZÁ UN HUEVO!",
	["Your free crate is ready!"] = "¡Tu caja gratis está lista!",
	["FREE SUPPLY CRATE!"] = "¡CAJA DE SUMINISTROS GRATIS!",
	["Keep playing! Your next gift opens when the timer runs out."] = "¡Sigue jugando! Tu próximo regalo se abre cuando acabe el tiempo.",
	["That's every gift for today! Come back tomorrow."] = "¡Ya abriste todos los regalos de hoy! Vuelve mañana.",
	["Not yet! Keep playing."] = "¡Todavía no! Sigue jugando.",
	["Your FREE CRATE is ready! Tap the CRATE button."] = "¡Tu CAJA GRATIS está lista! Toca el botón CAJA.",

	-- Night / campfire -------------------------------------------------------------------------------
	["It's night! The BASE and CAMPS are safe."] = "¡Es de noche! La BASE y los CAMPAMENTOS son seguros.",
	["Yum! Stay here till morning for a prize!"] = "¡Mmm! ¡Quédate hasta la mañana y gana un premio!",
	["Yum! Another marshmallow!"] = "¡Mmm! ¡Otro malvavisco!",
	["Yum, a toasty marshmallow! Full health!"] = "¡Mmm, un malvavisco tostado! ¡Vida al máximo!",
	["COZY NIGHT BONUS"] = "PREMIO NOCHE ACOGEDORA",
	["Roast a marshmallow"] = "Asar un malvavisco",
	["Cozy Campfire"] = "Fogata acogedora",
	["Recover Cargo"] = "Recoger bolsa",
	["Revive"] = "Revivir",

	-- Settings ----------------------------------------------------------------------------------------
	["AUDIO"] = "SONIDO",
	["CAMERA"] = "CÁMARA",
	["SCREEN"] = "PANTALLA",
	["LANGUAGE"] = "IDIOMA",
	["Music volume"] = "Volumen de la música",
	["Sound effects"] = "Efectos de sonido",
	["Ambience (birds, rain, insects)"] = "Ambiente (pájaros, lluvia, insectos)",
	["Camera shake"] = "Temblor de cámara",
	["Camera over right shoulder"] = "Cámara sobre el hombro derecho",
	["Red flash when hit"] = "Destello rojo al recibir daño",
	["Knockback when hit"] = "Empujón al recibir daño",
	["Dino name tags + health bars"] = "Nombres y barras de vida de los dinos",
	["Controls card on screen (C)"] = "Tarjeta de controles en pantalla (C)",
	["Bigger text (easier to read)"] = "Texto más grande (más fácil de leer)",
	["RESET TO DEFAULTS"] = "RESTABLECER",
	["Settings"] = "Ajustes",
}

-- touch wording -> PC wording (English), then the same swap back in Spanish
local Swaps = {
	{ "tap the button", "press [E]", "pulsa [E]", "toca el botón" },
	{ "Tap the button", "Press [E]", "Pulsa [E]", "Toca el botón" },
}

local function Patterns(T: (string) -> string, Up: (string) -> string)
	return {
		-- the Journey tab and goal titles
		{ "^JOURNEY (%d+/%d+)  ·  (.+)$", function(n, chapter)
			return `VIAJE {n}  ·  {T(chapter)}`
		end },
		{ "^TUTORIAL  ·  STEP (%d+/%d+)$", function(n)
			return `TUTORIAL  ·  PASO {n}`
		end },
		{ "^(.-)   (%d+/%d+)$", function(title, n)
			return `{T(title)}   {n}`
		end },
		{ "^REACH LEVEL (%d+)$", function(n)
			return `LLEGA AL NIVEL {n}`
		end },
		{ "^LV (%d+)  ·  GOAL (%d+)$", function(a, b)
			return `NV {a}  ·  META {b}`
		end },
		{ "^(%d+) m away$", function(n)
			return `a {n} m`
		end },
		{ "^LV (%d+)$", function(n)
			return `NV {n}`
		end },
		{ "^RANK (%d+)$", function(n)
			return `RANGO {n}`
		end },
		{ "^(.-) Tip: (.+)$", function(a, b)
			return `{T(a)} Consejo: {T(b)}`
		end },
		-- day / night dial: "DUSK IN 8:35"
		{ "^(%u[%u ]*) IN (%d+:%d+)$", function(phase, t)
			return `{T(phase)} EN {t}`
		end },
		-- backpack
		{ "^(%d+) / (%d+) fossils$", function(a, b)
			return `{a} / {b} fósiles`
		end },
		-- capture guide pieces
		{ "^1 of 3: Take out your LULLABY CONCH: press %[(%d+)%]%.$", function(n)
			return `1 de 3: Saca tu CARACOLA DE CUNA: pulsa [{n}].`
		end },
		{ "^1 of 3: Take out your LULLABY CONCH: tap slot (%d+)%.$", function(n)
			return `1 de 3: Saca tu CARACOLA DE CUNA: toca la casilla {n}.`
		end },
		{ "^Get the LULLABY CONCH at the ARMORY first %((%d+) coins%)%.$", function(n)
			return `Primero consigue la CARACOLA DE CUNA en la ARMERÍA ({n} monedas).`
		end },
		{ "^(.-) (%d+) coins to go!$", function(a, n)
			return `{T(a)} Te faltan {n} monedas: caza dinos para ganarlos.`
		end },
		-- death screen
		{ "^The (.+) got you!$", function(who)
			return `¡Te atrapó un {who}!`
		end },
		{ "^Back to the Outpost in (%d+)%.%.%.$", function(n)
			return `Volviendo a la base en {n}...`
		end },
		{ "^TIP: (.+)$", function(tip)
			return `CONSEJO: {T(tip)}`
		end },
		{ "^HANG ON! (%d+:%d+)$", function(t)
			return `¡AGUANTA! {t}`
		end },
		{ "^REVIVE NOW  (.+)$", function(price)
			return `REVIVIR YA  {price}`
		end },
		-- rewards
		{ "^%+(%d[%d,]*) Coins$", function(n)
			return `+{n} monedas`
		end },
		{ "^(%d[%d,]*) Coins$", function(n)
			return `{n} monedas`
		end },
		{ "^(%d[%d,]*) Amber$", function(n)
			return `{n} Ámbar`
		end },
		{ "^(%d[%d,]*) Fossil Shards$", function(n)
			return `{n} Fragmentos de Fósil`
		end },
		{ "^DAY (%d+)$", function(n)
			return `DÍA {n}`
		end },
		{ "^(%d+) DAY STREAK$", function(n)
			return if n == "1" then "RACHA: 1 DÍA" else `RACHA: {n} DÍAS`
		end },
		{ "^CLAIM DAY (%d+)!$", function(n)
			return `¡RECLAMA EL DÍA {n}!`
		end },
		{ "^A GIFT is ready! Tap the gift at the top%. %((%d+/%d+)%)$", function(n)
			return `¡Hay un REGALO listo! Toca el regalo de arriba. ({n})`
		end },
		{ "^A GIFT is ready! Tap GIFTS on the left%. %((%d+/%d+)%)$", function(n)
			return `¡Hay un REGALO listo! Toca REGALOS a la izquierda. ({n})`
		end },
		{ "^A GIFT is ready! Tap GIFTS at the top%. %((%d+/%d+)%)$", function(n)
			return `¡Hay un REGALO listo! Toca REGALOS arriba. ({n})`
		end },
		{ "^YOU BEAT (%d+) DINOS?!$", function(n)
			return `¡VENCISTE A {n} DINO{if n == "1" then "" else "S"}!`
		end },
		{ "^(%d+) DINOS IN A ROW!$", function(n)
			return `¡{n} DINOS SEGUIDOS!`
		end },
		{ "^%+(%d+) HEALED$", function(n)
			return `+{n} CURADO`
		end },
		{ "^(%d+) MIN$", function(n)
			return `{n} MIN`
		end },
		{ "^Played today: (%d+) min$", function(n)
			return `Hoy jugaste: {n} min`
		end },
		{ "^%+(%d[%d,]*) (%u+)$", function(n, kind)
			return `+{n} {T(kind)}`
		end },
		{ "^GIFT (%d+/%d+)$", function(n)
			return `REGALO {n}`
		end },
		{ "^NEW PLACE GIFT: (.+)$", function(place)
			return `REGALO DE LUGAR NUEVO: {T(place)}`
		end },
		{ "^This is (.+)'s bag%. Give them a moment to get it back!$", function(who)
			return `Esta es la bolsa de {who}. ¡Dale un momento para recuperarla!`
		end },
		{ "^(.+)'s satchel$", function(who)
			return `Bolsa de {who}`
		end },
		{ "^Next free crate in (.+)$", function(t)
			return `Próxima caja gratis en {t}`
		end },
		{ "^(.+) EGG! Hatch it in PETS!$", function(name)
			return `¡HUEVO DE {name}! Está en tu Guardería (MASCOTAS): ¡incúbalo y críalo!`
		end },
	}
end

return {
	Exact = Exact,
	Swaps = Swaps,
	Patterns = Patterns,
}
