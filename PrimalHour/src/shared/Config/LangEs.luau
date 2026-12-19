-- LangEs (v154): the Spanish lines for client/UI/Lang.
--   Exact     English line -> Spanish line. ALL-CAPS English lines also match their all-caps form.
--   Swaps     touch-screen wording -> PC wording (the PC line is the key), then back in Spanish.
--   Patterns  lines with numbers or names in them. T() translates a piece, Up() makes it ALL CAPS.
-- To add a line: copy the English exactly as it shows in the game (spaces and punctuation too).
-- Kid-friendly Spanish ("tú"), short words. Dino and item names stay in English.

local Exact = {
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
	["CREDITS"] = "CRÉDITOS",
	["FOSSILS"] = "FÓSILES",
	["SHARDS"] = "FRAGMENTOS",
	["BACKPACK"] = "MOCHILA",
	["EXPLORER"] = "EXPLORADOR",
	["RANGER"] = "GUARDABOSQUES",
	["PHOTO"] = "FOTO",
	["MENU"] = "MENÚ",
	["ADMIN"] = "ADMIN",
	["ULTIMATE: UNLOCK ONE IN CLASSES"] = "DEFINITIVA: CONSIGUE UNA EN CLASES",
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
	["SPEND YOUR CREDITS"] = "GASTA TUS CRÉDITOS",
	["BECOME A DINOSAUR"] = "CONVIÉRTETE EN DINOSAURIO",
	["GATE"] = "PUERTA",
	["DINO"] = "DINO",
	["TRADER"] = "COMERCIANTE",
	["CRAFTING"] = "FABRICAR",
	["ARMORY"] = "ARMERÍA",
	["GENE LAB"] = "LAB. GENÉTICO",
	["The gate is open. Walk outside the walls."] = "La puerta está abierta. Sal fuera de los muros.",
	["Walk to the gate panel and press [E] to open the gate."] = "Ve al panel de la puerta y pulsa [E] para abrirla.",
	["Walk to the gate panel and tap the button that pops up to open the gate."] = "Ve al panel de la puerta y toca el botón que aparece para abrirla.",
	["Follow the marker. Tap FIRE to shoot it. Dinos pay Credits!"] = "Sigue la marca. Toca DISPARA para dispararle. ¡Los dinos dan Créditos!",
	["Follow the marker. Hold [Right-click] to aim, [Left-click] to fire. Dinos pay Credits!"] = "Sigue la marca. Mantén [Clic derecho] para apuntar y [Clic izquierdo] para disparar. ¡Los dinos dan Créditos!",
	["Go to the glowing orange crystal and press [E]. Click the targets to swing your pickaxe."] = "Ve al cristal naranja brillante y pulsa [E]. Haz clic en los objetivos para usar tu pico.",
	["Go to the glowing orange crystal and tap the MINE button. Tap the targets to swing your pickaxe."] = "Ve al cristal naranja brillante y toca el botón MINAR. Toca los objetivos para usar tu pico.",
	["Bring it back to base, press [E] at the Salvage Trader and pick SELL EVERYTHING FOR CREDITS."] = "Llévalo a la base, pulsa [E] en el Comerciante y elige VENDER TODO POR CRÉDITOS.",
	["Go to the Crafting Station across the runway from the trader, press [E] and CRAFT a Bandage. Scrap from dinos makes better gear!"] = "Ve a la Estación de Fabricación, frente al comerciante, pulsa [E] y FABRICA una Venda. ¡La chatarra de los dinos hace mejor equipo!",
	["Walk to the ARMORY in the base and press [E] at the counter to buy better weapons."] = "Ve a la ARMERÍA de la base y pulsa [E] en el mostrador para comprar mejores armas.",
	["Go upstairs in the Command HQ to the GENE LAB and press [E]: hunt a species for DNA, then play as it!"] = "Sube al LAB. GENÉTICO del Cuartel y pulsa [E]: caza una especie para conseguir su ADN y ¡juega como ella!",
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
	["Shoot dinos. Earn Credits!"] = "Dispara a los dinos. ¡Gana Créditos!",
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
	["Dinos roam all over the Jungle. Bigger dinos pay more Credits and XP!"] = "Hay dinos por toda la Jungla. ¡Los más grandes dan más Créditos y XP!",
	["FIND THE BROKEN CLOCKTOWER"] = "ENCUENTRA LA TORRE DEL RELOJ ROTA",
	["Follow the marker. Landmarks pay big XP the first time you find them."] = "Sigue la marca. Los lugares famosos dan mucha XP la primera vez.",
	["EXPLORE MOSSY HOLLOW"] = "EXPLORA LA CUEVA MUSGOSA",
	["A cave just outside the base. Walk in to put it on your map."] = "Una cueva justo fuera de la base. Entra para ponerla en tu mapa.",
	["MINE 5 ORE VEINS"] = "MINA 5 VETAS",
	["Find shiny ore in a cave. Press [E] and swing! Sell it at the Pickaxe Stand."] = "Busca mineral brillante en una cueva. ¡Pulsa [E] y golpea! Véndelo en el Puesto de Picos.",
	["SURVIVE A NIGHT"] = "SOBREVIVE UNA NOCHE",
	["Big dinos come out at night, but you earn more XP! Stay near the base if it's scary."] = "De noche salen dinos grandes, ¡pero ganas más XP! Quédate cerca de la base si da miedo.",
	["Shipwreck Bay opens at Level 3."] = "Bahía Naufragio se abre en el Nivel 3.",
	["CROSS INTO SHIPWRECK BAY"] = "ENTRA EN BAHÍA NAUFRAGIO",
	["The barrier on the bridge is gone now. Cross over!"] = "La barrera del puente ya no está. ¡Cruza!",
	["GET A FISHING ROD"] = "CONSIGUE UNA CAÑA",
	["Buy a Reed Rod at the Fishing Hut on the river. Press [E] at the counter."] = "Compra una Caña de Junco en la Cabaña de Pesca del río. Pulsa [E] en el mostrador.",
	["CATCH 3 FISH"] = "PESCA 3 PECES",
	["Stand on the dock and cast with your rod. Reel it in when a fish bites!"] = "Ponte en el muelle y lanza tu caña. ¡Recoge cuando pique un pez!",
	["FIND SKULL ROCK"] = "ENCUENTRA LA ROCA CALAVERA",
	["A giant skull somewhere in the bay. Follow the marker."] = "Una calavera gigante en algún lugar de la bahía. Sigue la marca.",
	["EXPLORE THE DROWNED GROTTO"] = "EXPLORA LA GRUTA HUNDIDA",
	["A sea cave on the far west coast. Sapphires grow inside!"] = "Una cueva marina en la costa oeste. ¡Dentro crecen zafiros!",
	["Candy Land opens at Level 6."] = "Tierra Dulce se abre en el Nivel 6.",
	["CROSS INTO CANDY LAND"] = "ENTRA EN TIERRA DULCE",
	["The Candy Land bridge is open. Watch out for sugar-crazy dinos!"] = "El puente de Tierra Dulce está abierto. ¡Cuidado con los dinos locos por el azúcar!",
	["FIND THE SODA GEYSER"] = "ENCUENTRA EL GÉISER DE REFRESCO",
	["Follow the fizz. Landmarks pay big XP."] = "Sigue las burbujas. Los lugares famosos dan mucha XP.",
	["DIG UP A FOSSIL"] = "DESENTIERRA UN FÓSIL",
	["Find bones sticking out of the ground. Press [E] and brush!"] = "Busca huesos que salen del suelo. ¡Pulsa [E] y cepilla!",
	["CAPTURE A DINO"] = "CAPTURA UN DINO",
	["Play the Lullaby Conch at a dino until it sleeps. Then hold [E] next to it!"] = "Toca la Caracola de Cuna a un dino hasta que se duerma. ¡Luego mantén [E] a su lado!",
	["EXPLORE GUMDROP CAVERNS"] = "EXPLORA LAS CAVERNAS DE GOMINOLA",
	["A sweet cave on the east coast, full of Amethyst."] = "Una cueva dulce en la costa este, llena de Amatista.",
	["The Toy Box opens at Level 10."] = "La Caja de Juguetes se abre en el Nivel 10.",
	["CROSS INTO THE TOY BOX"] = "ENTRA EN LA CAJA DE JUGUETES",
	["Through the giant toy arch. Everything here is bigger than you!"] = "Pasa el arco de juguete gigante. ¡Aquí todo es más grande que tú!",
	["FIND THE TOY CASTLE"] = "ENCUENTRA EL CASTILLO DE JUGUETE",
	["Follow the marker to the castle."] = "Sigue la marca hasta el castillo.",
	["HUNT 10 TOY BOX DINOS"] = "CAZA 10 DINOS DE LA CAJA DE JUGUETES",
	["Toy Box dinos are tougher, and they pay much more."] = "Los dinos de la Caja de Juguetes son más duros y dan mucho más.",
	["EXPLORE THE TOY CHEST VAULTS"] = "EXPLORA LOS BAÚLES DE JUGUETES",
	["A cave on the west coast of the Toy Box."] = "Una cueva en la costa oeste de la Caja de Juguetes.",
	["BEAT A CAVE ELDER"] = "DERROTA A UN ANCIANO DE CUEVA",
	["Every cave has a giant Elder in its deepest chamber. Bring friends! (Optional)"] = "Cada cueva tiene un Anciano gigante en su sala más profunda. ¡Lleva amigos! (Opcional)",
	["The Ice Age opens at Level 15."] = "La Era de Hielo se abre en el Nivel 15.",
	["CROSS INTO THE ICE AGE"] = "ENTRA EN LA ERA DE HIELO",
	["Bundle up! The Ice Age bridge is open."] = "¡Abrígate! El puente de la Era de Hielo está abierto.",
	["FIND THE MAMMOTH GRAVEYARD"] = "ENCUENTRA EL CEMENTERIO DE MAMUTS",
	["Giant tusks in the snow. Follow the marker."] = "Colmillos gigantes en la nieve. Sigue la marca.",
	["EXPLORE FROSTBITE CAVERNS"] = "EXPLORA LAS CAVERNAS HELADAS",
	["An icy cave on the east coast. Sunstone grows deep inside."] = "Una cueva helada en la costa este. Dentro crece Piedra Solar.",
	["MINE 10 VEINS IN FROSTBITE"] = "MINA 10 VETAS EN LAS CAVERNAS HELADAS",
	["Better picks break better ore. Craft them at the Pickaxe Stand."] = "Mejores picos rompen mejor mineral. Fabrícalos en el Puesto de Picos.",
	["HUNT 15 ICE AGE DINOS"] = "CAZA 15 DINOS DE LA ERA DE HIELO",
	["Woolly, frosty and dangerous. Team up if you can!"] = "Peludos, helados y peligrosos. ¡Haz equipo si puedes!",
	["The Magma Fields open at Level 20."] = "Los Campos de Magma se abren en el Nivel 20.",
	["CROSS INTO THE MAGMA FIELDS"] = "ENTRA EN LOS CAMPOS DE MAGMA",
	["The hottest, most dangerous place in the valley. Good luck, Ranger."] = "El lugar más caliente y peligroso del valle. Buena suerte, Guardabosques.",
	["FIND THE LAVA LAKE LOOKOUT"] = "ENCUENTRA EL MIRADOR DEL LAGO DE LAVA",
	["Follow the marker up to the rim of the volcano."] = "Sigue la marca hasta el borde del volcán.",
	["EXPLORE THE MAGMA DEPTHS"] = "EXPLORA LAS PROFUNDIDADES DE MAGMA",
	["The deepest cave of all. Voidcrystal hides at the bottom."] = "La cueva más profunda de todas. En el fondo se esconde el Cristal del Vacío.",
	["CATCH 3 LAVA FISH"] = "PESCA 3 PECES DE LAVA",
	["Fish at the Lava Dock. You need a heatproof rod (Obsidian Rod or better)."] = "Pesca en el Muelle de Lava. Necesitas una caña resistente al calor (Caña de Obsidiana o mejor).",
	["HELP BEAT A NIGHT BOSS"] = "AYUDA A DERROTAR A UN JEFE NOCTURNO",
	["Bosses rise at night. Beat a Magma boss and something cracks open... (Optional)"] = "Los jefes salen de noche. Derrota a un jefe de Magma y algo se abrirá... (Opcional)",
	["Keep going: the best gear in the game unlocks on the way to 40."] = "Sigue así: el mejor equipo se desbloquea camino al 40.",
	["FIND THE FRACTURE"] = "ENCUENTRA LA FRACTURA",
	["A crack in time hides far away. Beat a Magma boss to open it. (Optional)"] = "Una grieta en el tiempo se esconde lejos. Derrota a un jefe de Magma para abrirla. (Opcional)",
	["HUNT 50 DINOS"] = "CAZA 50 DINOS",
	["Anywhere you like. Night hunts give x1.75 XP!"] = "Donde quieras. ¡Cazar de noche da x1.75 XP!",
	["MINE 30 ORE VEINS"] = "MINA 30 VETAS",
	["Any cave. A Crystal Bloom makes veins regrow fast: watch the map."] = "Cualquier cueva. Una Floración de Cristal hace que las vetas vuelvan rápido: mira el mapa.",
	["CATCH 20 FISH"] = "PESCA 20 PECES",
	["Water or lava. Rare fish sell for a fortune."] = "Agua o lava. Los peces raros valen una fortuna.",
	["Ten more levels to the top."] = "Diez niveles más hasta la cima.",
	["HUNT 100 DINOS"] = "CAZA 100 DINOS",
	["A true Legend has hunted them all."] = "Una verdadera Leyenda los ha cazado a todos.",
	["BEAT 3 CAVE ELDERS"] = "DERROTA A 3 ANCIANOS DE CUEVA",
	["Elders come back 10 minutes after they're beaten. Bring friends! (Optional)"] = "Los Ancianos vuelven 10 minutos después de ser derrotados. ¡Lleva amigos! (Opcional)",
	["HELP BEAT 3 NIGHT BOSSES"] = "AYUDA A DERROTAR 3 JEFES NOCTURNOS",
	["Follow the red marker at night and team up. (Optional)"] = "Sigue la marca roja de noche y haz equipo. (Opcional)",
	["Almost there!"] = "¡Ya casi!",
	["Max level! Then you can REBIRTH for Rebirth Tokens."] = "¡Nivel máximo! Luego puedes RENACER para ganar Fichas de Renacer.",
	["It's night! Survive until dawn: stay inside the base walls, or hunt for x1.75 XP."] = "¡Es de noche! Sobrevive hasta el amanecer: quédate dentro de la base, o caza para ganar x1.75 XP.",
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
	["Step 1 of 3: Hold your LULLABY CONCH (the pink shell). Pick it on your gun bar, or add it from your BAG."] = "Paso 1 de 3: Saca tu CARACOLA DE CUNA (la concha rosa). Elígela en tu barra de armas, o añádela desde tu BOLSA.",
	["Step 2 of 3: Aim at a dino and play the Conch again and again until its SLEEP bar is full."] = "Paso 2 de 3: Apunta a un dino y toca la Caracola una y otra vez hasta llenar su barra de SUEÑO.",
	["Step 3 of 3: It's ASLEEP! Run to it and HOLD [E] next to it to capture it. Hurry, it wakes up soon!"] = "Paso 3 de 3: ¡Está DORMIDO! Corre hacia él y MANTÉN [E] a su lado para capturarlo. ¡Rápido, despierta pronto!",
	["Step 3 of 3: It's ASLEEP! Run to it and HOLD the CAPTURE button to capture it. Hurry, it wakes up soon!"] = "Paso 3 de 3: ¡Está DORMIDO! Corre hacia él y MANTÉN el botón CAPTURAR para capturarlo. ¡Rápido, despierta pronto!",

	-- Death / downed ---------------------------------------------------------------------------------
	["KNOCKED OUT!"] = "¡NOQUEADO!",
	["You ran out of health!"] = "¡Te quedaste sin vida!",
	["DOWNED!"] = "¡CAÍDO!",
	["Crawl to a friend! Hold GIVE UP to respawn."] = "¡Arrástrate hacia un amigo! Mantén RENDIRSE para volver.",
	["Crawl to a friend! Hold [X] to give up."] = "¡Arrástrate hacia un amigo! Mantén [X] para rendirte.",
	["Your bag dropped where you fell. Go get it back!"] = "Tu bolsa se cayó donde caíste. ¡Ve a recuperarla!",
	["Your bag dropped where you fell. Go back and grab it!"] = "Tu bolsa se cayó donde caíste. ¡Vuelve a buscarla!",
	["Plant-eaters fight back when you hurt them. Step back after a few hits!"] = "Los herbívoros se defienden si les haces daño. ¡Aléjate después de unos golpes!",
	["This one guards its home. Back away and it calms down!"] = "Este cuida su casa. ¡Aléjate y se calmará!",
	["Hunters come in packs. Stay with friends, or fight near a camp!"] = "Los cazadores van en manada. ¡Quédate con amigos o pelea cerca de un campamento!",
	["Mutants are tough! Get a stronger weapon at the ARMORY first."] = "¡Los mutantes son duros! Consigue un arma más fuerte en la ARMERÍA.",
	["Giant dinos need a team. Everyone shoot its HEAD!"] = "Los dinos gigantes necesitan un equipo. ¡Todos a la CABEZA!",
	["Watch your step out there! Heal up with a Bandage."] = "¡Cuidado por dónde pisas! Cúrate con una Venda.",
	["Upgrade your gun at the ARMORY in the base!"] = "¡Mejora tu arma en la ARMERÍA de la base!",
	["Aim for the HEAD or HORNS for CRITICAL hits!"] = "¡Apunta a la CABEZA o los CUERNOS para golpes CRÍTICOS!",
	["Aim for the HEAD for CRITICAL hits (x2 damage)!"] = "¡Apunta a la CABEZA para golpes CRÍTICOS (x2 de daño)!",

	-- Daily rewards / gifts / crate -----------------------------------------------------------------
	["DAILY REWARDS"] = "PREMIOS DIARIOS",
	["Log in every day for bigger and bigger prizes!"] = "¡Entra cada día para ganar premios cada vez más grandes!",
	["TODAY"] = "HOY",
	["CLAIM ME!"] = "¡RECLÁMAME!",
	["SOON"] = "PRONTO",
	["NEW!"] = "¡NUEVO!",
	["WOW!"] = "¡GUAU!",
	["BIG PRIZE"] = "GRAN PREMIO",
	["Come back every day! Miss a day and you start again at day 1."] = "¡Vuelve cada día! Si faltas un día, empiezas otra vez en el día 1.",
	["FREE CRATE!"] = "¡CAJA GRATIS!",
	["FREE CRATE"] = "CAJA GRATIS",
	["FREE REWARDS!"] = "¡PREMIOS GRATIS!",
	["Keep playing to open every gift! New gifts every day."] = "¡Sigue jugando para abrir todos los regalos! Regalos nuevos cada día.",
	["PLAYTIME GIFTS"] = "REGALOS POR JUGAR",
	["GIFTS"] = "REGALOS",
	["CLAIM!"] = "¡ABRIR!",
	["BIG!"] = "¡GRANDE!",
	["1 HOUR"] = "1 HORA",
	["Opening..."] = "Abriendo...",
	["A free crate every 4 hours, even while you're away!"] = "¡Una caja gratis cada 4 horas, aunque no estés jugando!",
	["You already opened this one!"] = "¡Ya abriste este!",
	["Keep playing! This gift opens when its timer runs out."] = "¡Sigue jugando! Este regalo se abre cuando acabe su tiempo.",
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
	["Night is here! Scared? The BASE and CAMPS are safe: dinos can't get in!"] = "¡Llegó la noche! ¿Miedo? La BASE y los CAMPAMENTOS son seguros: ¡los dinos no pueden entrar!",
	["Yum, a toasty marshmallow! You're safe here. Stay till morning for a COZY NIGHT bonus!"] = "¡Mmm, un malvavisco tostado! Aquí estás a salvo. ¡Quédate hasta la mañana para un premio de NOCHE ACOGEDORA!",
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
		{ "^Step 1 of 3: Hold your LULLABY CONCH %(the pink shell%): press %[(%d+)%] on your gun bar%.$", function(n)
			return `Paso 1 de 3: Saca tu CARACOLA DE CUNA (la concha rosa): pulsa [{n}] en tu barra de armas.`
		end },
		{ "^Step 1 of 3: Hold your LULLABY CONCH %(the pink shell%): tap slot (%d+) on your gun bar%.$", function(n)
			return `Paso 1 de 3: Saca tu CARACOLA DE CUNA (la concha rosa): toca la casilla {n} de tu barra de armas.`
		end },
		{ "^First get the LULLABY CONCH at the Armory %((%d+) Credits%)%. Its sleepy song puts dinos to sleep!$", function(n)
			return `Primero consigue la CARACOLA DE CUNA en la Armería ({n} Créditos). ¡Su canción duerme a los dinos!`
		end },
		{ "^(.-) You need (%d+) more Credits: hunt dinos to earn them%.$", function(a, n)
			return `{T(a)} Te faltan {n} Créditos: caza dinos para ganarlos.`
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
		{ "^BLEEDING OUT (%d+:%d+)$", function(t)
			return `¡AGUANTA! {t}`
		end },
		{ "^REVIVE NOW  (.+)$", function(price)
			return `REVIVIR YA  {price}`
		end },
		-- rewards
		{ "^%+(%d[%d,]*) Credits$", function(n)
			return `+{n} Créditos`
		end },
		{ "^(%d[%d,]*) Credits$", function(n)
			return `{n} Créditos`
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
		{ "^(%d+) MIN$", function(n)
			return `{n} MIN`
		end },
		{ "^Played today: (%d+) min$", function(n)
			return `Hoy jugaste: {n} min`
		end },
		{ "^%+(%d+) (%u+)$", function(n, kind)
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
		{ "^(.+) EGG! It's in your Dino Nursery %(PETS%): hatch it and raise your own!$", function(name)
			return `¡HUEVO DE {name}! Está en tu Guardería (MASCOTAS): ¡incúbalo y críalo!`
		end },
	}
end

return {
	Exact = Exact,
	Swaps = Swaps,
	Patterns = Patterns,
}
