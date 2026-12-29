import Foundation

public enum TextKey: String, CaseIterable, Sendable {
    case tray, general, settingsMenu, quit
    case desktop, editDesktop, showDesktop, hideDesktop, done, configure, editHint, desktopFull, desktopEmpty
    case screen, mainScreen, disconnected, background, theme, themeNote, transparency, blurWallpaper, copyLayout, copyQuestion, replace
    case backup, exportSettings, importSettings, importQuestion, importDetail, importFailed, importInvalid, exportFailed
    case batterySaver, batterySaverDetail
    case widgetNoData, updateNow
    case allBlocks, allBlocksDetail, blocks, size, sizeCompact, sizeSmall, sizeMedium, sizeLarge, sizeMoved, sizeNoRoom
    case mapLabel, mapHint, blockRemoved, items, moveUp, moveDown
    case add, remove, moveLeft, moveRight
    case trayRisky, trayHidden, trayPreview
    case bar, separators, spacing, leadingMargin, trailingMargin
    case chart, period, legend, legendText, value, showValue, format, twoLines
    case color, automatic, byLevel, otherColor, yellowFrom, redFrom, yellowBelow, redBelow
    case openAtLogin, loginNeedsApproval, loginFailed
    case updateEvery, networkUnit, language, systemLanguage
    case restoreDefaults, restoreQuestion, restoreDetail, restore, cancel
    case settingsAlert, settingsCorrupted, settingsUnreadable, saveFailed
    case edit, undo, redo, cut, copy, paste, selectAll, window, close
}

/// Textos da interface no idioma escolhido.
public struct Texts: Equatable, Sendable {
    public let language: AppLanguage
    private let column: Int

    public init(_ language: AppLanguage) {
        self.language = language.resolved()
        column = AppLanguage.translated.firstIndex(of: self.language) ?? 1
    }

    public subscript(key: TextKey) -> String { Self.table[key]?[column] ?? key.rawValue }

    /// Texto com um trecho variável no lugar de `%@`.
    public func format(_ key: TextKey, _ argument: String) -> String {
        self[key].replacingOccurrences(of: "%@", with: argument)
    }

    public func title(_ metric: MetricID) -> String { Self.metricTitles[metric]?[column] ?? metric.rawValue }
    public func title(_ group: MetricGroup) -> String { Self.groupTitles[group]?[column] ?? group.rawValue }
    public func title(_ chart: ChartKind) -> String { Self.chartTitles[chart]?[column] ?? chart.rawValue }
    public func title(_ size: BlockSize) -> String {
        switch size {
        case .compact: self[.sizeCompact]
        case .small: self[.sizeSmall]
        case .medium: self[.sizeMedium]
        case .large: self[.sizeLarge]
        }
    }
    public func title(_ theme: BlockTheme) -> String { Self.themeTitles[theme]?[column] ?? theme.rawValue }
    public func title(_ label: LabelStyle) -> String { Self.labelTitles[label]?[column] ?? label.rawValue }

    /// Legenda padrão da métrica.
    public func defaultLabel(_ metric: MetricID) -> String { Self.metricLabels[metric]?[column] ?? "" }

    /// Legenda do item: a escrita pela pessoa ou a padrão.
    public func label(of item: DisplayItem) -> String { item.style.labelText ?? defaultLabel(item.metric) }

    /// Título do bloco no desktop, onde o nome inteiro cabe.
    public func blockTitle(of item: DisplayItem) -> String { item.style.labelText ?? title(item.metric) }

    public func name(_ language: AppLanguage) -> String { language.ownName ?? self[.systemLanguage] }
}

// MARK: Traduções
// Colunas na ordem de AppLanguage.translated: pt-BR, en, es, fr, de, it.

extension Texts {
    static let table: [TextKey: [String]] = [
        .desktop: ["Desktop", "Desktop", "Escritorio", "Bureau", "Schreibtisch", "Scrivania"],
        .editDesktop: ["Editar desktop", "Edit Desktop", "Editar escritorio", "Modifier le bureau", "Schreibtisch bearbeiten", "Modifica scrivania"],
        .showDesktop: ["Mostrar no desktop", "Show on Desktop", "Mostrar en el escritorio", "Afficher sur le bureau", "Auf Schreibtisch anzeigen", "Mostra sulla scrivania"],
        .hideDesktop: ["Ocultar do desktop", "Hide from Desktop", "Ocultar del escritorio", "Masquer du bureau", "Vom Schreibtisch ausblenden", "Nascondi dalla scrivania"],
        .done: ["Concluir", "Done", "Listo", "Terminé", "Fertig", "Fine"],
        .configure: ["Configurar", "Options", "Configurar", "Configurer", "Anpassen", "Configura"],
        .editHint: [
            "Arraste para mover. Puxe o canto para mudar o tamanho.",
            "Drag to move. Pull the corner to resize.",
            "Arrastra para mover. Tira de la esquina para cambiar el tamaño.",
            "Faites glisser pour déplacer. Tirez le coin pour redimensionner.",
            "Zum Bewegen ziehen. An der Ecke ziehen, um die Größe zu ändern.",
            "Trascina per spostare. Tira l’angolo per ridimensionare."],
        .desktopFull: [
            "Não há espaço livre. Remova ou diminua um bloco.",
            "There is no free space. Remove or shrink a block.",
            "No hay espacio libre. Elimina o reduce un bloque.",
            "Il n’y a plus de place. Supprimez ou réduisez un bloc.",
            "Kein freier Platz. Entferne oder verkleinere einen Block.",
            "Non c’è spazio libero. Rimuovi o riduci un blocco."],
        .desktopEmpty: ["Nenhum bloco no desktop.", "No blocks on the desktop.", "No hay bloques en el escritorio.", "Aucun bloc sur le bureau.", "Keine Blöcke auf dem Schreibtisch.", "Nessun blocco sulla scrivania."],
        .screen: ["Tela", "Display", "Pantalla", "Écran", "Bildschirm", "Schermo"],
        .mainScreen: ["Principal", "Main", "Principal", "Principal", "Hauptbildschirm", "Principale"],
        .disconnected: ["%@ (desconectada)", "%@ (disconnected)", "%@ (desconectada)", "%@ (déconnecté)", "%@ (nicht verbunden)", "%@ (scollegato)"],
        .background: ["Fundo dos blocos", "Block background", "Fondo de los bloques", "Fond des blocs", "Blockhintergrund", "Sfondo dei blocchi"],
        .allBlocks: ["Todos os blocos", "All blocks", "Todos los bloques", "Tous les blocs", "Alle Blöcke", "Tutti i blocchi"],
        .allBlocksDetail: ["Tema e transparência", "Theme and transparency", "Tema y transparencia", "Thème et transparence", "Thema und Transparenz", "Tema e trasparenza"],
        .blocks: ["Blocos", "Blocks", "Bloques", "Blocs", "Blöcke", "Blocchi"],
        .size: ["Tamanho", "Size", "Tamaño", "Taille", "Größe", "Dimensione"],
        .sizeCompact: ["Compacto", "Compact", "Compacto", "Compact", "Kompakt", "Compatto"],
        .sizeSmall: ["Pequeno", "Small", "Pequeño", "Petit", "Klein", "Piccolo"],
        .sizeMedium: ["Médio", "Medium", "Mediano", "Moyen", "Mittel", "Medio"],
        .sizeLarge: ["Grande", "Large", "Grande", "Grand", "Groß", "Grande"],
        .sizeMoved: [
            "O bloco mudou de lugar para caber nesse tamanho.", "The block moved to fit this size.",
            "El bloque cambió de lugar para caber con ese tamaño.", "Le bloc a été déplacé pour tenir à cette taille.",
            "Der Block wurde verschoben, damit die Größe passt.", "Il blocco è stato spostato per adattarsi a questa dimensione.",
        ],
        .sizeNoRoom: [
            "Não há espaço livre para esse tamanho.", "There is no free space for this size.", "No hay espacio libre para ese tamaño.",
            "Il n’y a pas de place pour cette taille.", "Für diese Größe ist kein Platz frei.", "Non c’è spazio libero per questa dimensione.",
        ],
        .mapLabel: [
            "Posição dos blocos na tela", "Block positions on the display", "Posición de los bloques en la pantalla",
            "Position des blocs sur l’écran", "Position der Blöcke auf dem Bildschirm", "Posizione dei blocchi sullo schermo",
        ],
        .mapHint: [
            "Clique para mover os blocos no desktop.", "Click to move the blocks on the desktop.", "Haz clic para mover los bloques en el escritorio.",
            "Cliquez pour déplacer les blocs sur le bureau.", "Klicken, um die Blöcke auf dem Schreibtisch zu bewegen.", "Fai clic per spostare i blocchi sulla scrivania.",
        ],
        .blockRemoved: ["%@: removido", "%@: removed", "%@: eliminado", "%@ : supprimé", "%@: entfernt", "%@: rimosso"],
        .items: ["Itens", "Items", "Elementos", "Éléments", "Elemente", "Elementi"],
        .moveUp: ["Mover para cima", "Move up", "Mover hacia arriba", "Déplacer vers le haut", "Nach oben bewegen", "Sposta in alto"],
        .moveDown: ["Mover para baixo", "Move down", "Mover hacia abajo", "Déplacer vers le bas", "Nach unten bewegen", "Sposta in basso"],
        .theme: ["Tema", "Theme", "Tema", "Thème", "Thema", "Tema"],
        .themeNote: [
            "O tema vale também para os widgets da Apple. A transparência deles é definida pelo macOS.",
            "The theme also applies to the Apple widgets. Their transparency is set by macOS.",
            "El tema también se aplica a los widgets de Apple. Su transparencia la define macOS.",
            "Le thème s’applique aussi aux widgets Apple. Leur transparence est gérée par macOS.",
            "Das Thema gilt auch für die Apple-Widgets. Deren Transparenz legt macOS fest.",
            "Il tema vale anche per i widget Apple. La loro trasparenza è gestita da macOS.",
        ],
        .transparency: ["Transparência", "Transparency", "Transparencia", "Transparence", "Transparenz", "Trasparenza"],
        .blurWallpaper: ["Desfocar o papel de parede", "Blur the wallpaper", "Desenfocar el fondo de pantalla", "Flouter le fond d’écran", "Hintergrundbild weichzeichnen", "Sfoca lo sfondo della scrivania"],
        .copyLayout: ["Copiar layout de outra tela", "Copy layout from another display", "Copiar diseño de otra pantalla", "Copier la disposition d’un autre écran", "Layout eines anderen Bildschirms kopieren", "Copia layout da un altro schermo"],
        .copyQuestion: [
            "Substituir o layout desta tela pelo de %@?",
            "Replace this display’s layout with the one from %@?",
            "¿Sustituir el diseño de esta pantalla por el de %@?",
            "Remplacer la disposition de cet écran par celle de %@ ?",
            "Layout dieses Bildschirms durch das von %@ ersetzen?",
            "Sostituire il layout di questo schermo con quello di %@?"],
        .replace: ["Substituir", "Replace", "Sustituir", "Remplacer", "Ersetzen", "Sostituisci"],
        .backup: ["Layouts e configurações", "Layouts and settings", "Diseños y ajustes", "Dispositions et réglages", "Layouts und Einstellungen", "Layout e impostazioni"],
        .exportSettings: ["Exportar…", "Export…", "Exportar…", "Exporter…", "Exportieren …", "Esporta…"],
        .importSettings: ["Importar…", "Import…", "Importar…", "Importer…", "Importieren …", "Importa…"],
        .importQuestion: ["Substituir as configurações atuais?", "Replace the current settings?", "¿Sustituir los ajustes actuales?", "Remplacer les réglages actuels ?", "Aktuelle Einstellungen ersetzen?", "Sostituire le impostazioni attuali?"],
        .importDetail: [
            "O tray, os layouts do desktop e as opções gerais passam a ser os do arquivo.",
            "The menu bar, desktop layouts and general options will come from the file.",
            "La barra de menús, los diseños del escritorio y las opciones generales serán los del archivo.",
            "La barre des menus, les dispositions du bureau et les options générales seront celles du fichier.",
            "Menüleiste, Schreibtisch-Layouts und allgemeine Optionen werden aus der Datei übernommen.",
            "La barra dei menu, i layout della scrivania e le opzioni generali saranno quelli del file."],
        .importFailed: ["Não foi possível importar", "Could not import", "No se pudo importar", "Importation impossible", "Import nicht möglich", "Impossibile importare"],
        .importInvalid: [
            "O arquivo não é uma exportação do Mac Monitor. Nada foi alterado.",
            "This file is not a Mac Monitor export. Nothing was changed.",
            "El archivo no es una exportación de Mac Monitor. No se ha cambiado nada.",
            "Ce fichier n’est pas une exportation de Mac Monitor. Rien n’a été modifié.",
            "Diese Datei ist kein Export von Mac Monitor. Es wurde nichts geändert.",
            "Il file non è un’esportazione di Mac Monitor. Non è stato modificato nulla."],
        .exportFailed: ["Não foi possível exportar", "Could not export", "No se pudo exportar", "Exportation impossible", "Export nicht möglich", "Impossibile esportare"],
        .updateNow: ["Atualizar agora", "Update now", "Actualizar ahora", "Actualiser", "Jetzt aktualisieren", "Aggiorna ora"],
        .widgetNoData: ["Abra o Mac Monitor", "Open Mac Monitor", "Abre Mac Monitor", "Ouvrez Mac Monitor", "Mac Monitor öffnen", "Apri Mac Monitor"],
        .batterySaver: ["Economizar na bateria", "Save energy on battery", "Ahorrar con batería", "Économiser sur batterie", "Im Batteriebetrieb sparen", "Risparmia con la batteria"],
        .batterySaverDetail: [
            "Fora da tomada, atualiza a cada 5 s.",
            "When unplugged, updates every 5 s.",
            "Sin conexión a la corriente, actualiza cada 5 s.",
            "Sur batterie, actualisation toutes les 5 s.",
            "Ohne Netzteil wird alle 5 s aktualisiert.",
            "Senza alimentatore, aggiorna ogni 5 s."],
        .tray: ["System tray", "Menu bar", "Barra de menús", "Barre des menus", "Menüleiste", "Barra dei menu"],
        .general: ["Geral", "General", "General", "Général", "Allgemein", "Generali"],
        .settingsMenu: ["Configurações…", "Settings…", "Ajustes…", "Réglages…", "Einstellungen …", "Impostazioni…"],
        .quit: ["Sair do Mac Monitor", "Quit Mac Monitor", "Salir de Mac Monitor", "Quitter Mac Monitor", "Mac Monitor beenden", "Esci da Mac Monitor"],
        .add: ["Adicionar", "Add", "Añadir", "Ajouter", "Hinzufügen", "Aggiungi"],
        .remove: ["Remover", "Remove", "Eliminar", "Supprimer", "Entfernen", "Rimuovi"],
        .moveLeft: ["Mover para a esquerda", "Move left", "Mover a la izquierda", "Déplacer vers la gauche", "Nach links bewegen", "Sposta a sinistra"],
        .moveRight: ["Mover para a direita", "Move right", "Mover a la derecha", "Déplacer vers la droite", "Nach rechts bewegen", "Sposta a destra"],
        .trayRisky: [
            "O tray está largo e pode sumir na tela com notch.",
            "This layout is wide and may disappear on the display with the notch.",
            "Este diseño es ancho y puede desaparecer en la pantalla con notch.",
            "Cette disposition est large et peut disparaître sur l’écran à encoche.",
            "Dieses Layout ist breit und kann auf dem Display mit Notch verschwinden.",
            "Questo layout è largo e può sparire sullo schermo con il notch."],
        .trayHidden: [
            "O macOS escondeu o tray por falta de espaço ao lado do notch. Remova itens, legendas ou valores.",
            "macOS hid Mac Monitor because there is not enough room beside the notch. Remove items, labels or values.",
            "macOS ocultó Mac Monitor por falta de espacio junto al notch. Elimina elementos, etiquetas o valores.",
            "macOS a masqué Mac Monitor faute de place à côté de l’encoche. Supprimez des éléments, des légendes ou des valeurs.",
            "macOS hat Mac Monitor ausgeblendet, weil neben der Notch zu wenig Platz ist. Entferne Elemente, Beschriftungen oder Werte.",
            "macOS ha nascosto Mac Monitor per mancanza di spazio accanto al notch. Rimuovi elementi, etichette o valori."],
        .trayPreview: ["Prévia do system tray", "Menu bar preview", "Vista previa de la barra de menús", "Aperçu de la barre des menus", "Vorschau der Menüleiste", "Anteprima della barra dei menu"],
        .bar: ["Barra", "Layout", "Diseño", "Disposition", "Layout", "Layout"],
        .separators: ["Separador entre os itens", "Separator between items", "Separador entre elementos", "Séparateur entre les éléments", "Trennlinie zwischen Elementen", "Separatore tra gli elementi"],
        .spacing: ["Espaçamento entre os itens", "Spacing between items", "Espaciado entre elementos", "Espacement entre les éléments", "Abstand zwischen Elementen", "Spaziatura tra gli elementi"],
        .leadingMargin: ["Margem no início", "Margin at the start", "Margen al inicio", "Marge au début", "Rand am Anfang", "Margine all’inizio"],
        .trailingMargin: ["Margem no fim", "Margin at the end", "Margen al final", "Marge à la fin", "Rand am Ende", "Margine alla fine"],
        .chart: ["Gráfico", "Chart", "Gráfico", "Graphique", "Diagramm", "Grafico"],
        .period: ["Período", "Period", "Periodo", "Période", "Zeitraum", "Periodo"],
        .legend: ["Legenda", "Label", "Etiqueta", "Légende", "Beschriftung", "Etichetta"],
        .legendText: ["Texto da legenda", "Label text", "Texto de la etiqueta", "Texte de la légende", "Beschriftungstext", "Testo dell’etichetta"],
        .value: ["Valor", "Value", "Valor", "Valeur", "Wert", "Valore"],
        .showValue: ["Mostrar valor", "Show value", "Mostrar valor", "Afficher la valeur", "Wert anzeigen", "Mostra valore"],
        .format: ["Formato", "Format", "Formato", "Format", "Format", "Formato"],
        .twoLines: ["Em duas linhas", "On two lines", "En dos líneas", "Sur deux lignes", "Zweizeilig", "Su due righe"],
        .color: ["Cor", "Color", "Color", "Couleur", "Farbe", "Colore"],
        .automatic: ["Automática", "Automatic", "Automático", "Automatique", "Automatisch", "Automatico"],
        .byLevel: ["Por nível", "By level", "Por nivel", "Selon le niveau", "Nach Auslastung", "In base al livello"],
        .otherColor: ["Outra cor", "Other color", "Otro color", "Autre couleur", "Andere Farbe", "Altro colore"],
        .yellowFrom: ["Amarelo a partir de", "Yellow from", "Amarillo desde", "Jaune à partir de", "Gelb ab", "Giallo da"],
        .yellowBelow: ["Amarelo abaixo de", "Yellow below", "Amarillo por debajo de", "Jaune en dessous de", "Gelb unter", "Giallo sotto"],
        .redBelow: ["Vermelho abaixo de", "Red below", "Rojo por debajo de", "Rouge en dessous de", "Rot unter", "Rosso sotto"],
        .redFrom: ["Vermelho a partir de", "Red from", "Rojo desde", "Rouge à partir de", "Rot ab", "Rosso da"],
        .openAtLogin: ["Abrir junto com o Mac", "Open at login", "Abrir al iniciar sesión", "Ouvrir à la connexion", "Bei der Anmeldung öffnen", "Apri al login"],
        .loginNeedsApproval: [
            "Falta autorizar em Ajustes do Sistema > Geral > Itens de Início.",
            "Allow it in System Settings > General > Login Items.",
            "Falta autorizarlo en Ajustes del Sistema > General > Ítems de inicio.",
            "À autoriser dans Réglages Système > Général > Ouverture.",
            "Erlaube es in den Systemeinstellungen > Allgemein > Anmeldeobjekte.",
            "Autorizzalo in Impostazioni di Sistema > Generali > Elementi login."],
        .loginFailed: ["Não foi possível alterar: %@", "Could not change this: %@", "No se pudo cambiar: %@", "Modification impossible : %@", "Änderung nicht möglich: %@", "Impossibile modificare: %@"],
        .updateEvery: ["Atualizar a cada", "Update every", "Actualizar cada", "Actualiser toutes les", "Aktualisieren alle", "Aggiorna ogni"],
        .networkUnit: ["Unidade de rede", "Network unit", "Unidad de red", "Unité réseau", "Netzwerkeinheit", "Unità di rete"],
        .language: ["Idioma", "Language", "Idioma", "Langue", "Sprache", "Lingua"],
        .systemLanguage: ["Igual ao sistema", "Same as system", "Igual que el sistema", "Identique au système", "Wie das System", "Come il sistema"],
        .restoreDefaults: ["Restaurar o padrão…", "Reset to defaults…", "Restaurar valores por defecto…", "Rétablir les réglages par défaut…", "Standard wiederherstellen …", "Ripristina impostazioni predefinite…"],
        .restoreQuestion: ["Restaurar todas as configurações?", "Reset all settings?", "¿Restaurar todos los ajustes?", "Rétablir tous les réglages ?", "Alle Einstellungen zurücksetzen?", "Ripristinare tutte le impostazioni?"],
        .restoreDetail: [
            "O layout que você montou será substituído pelo inicial. O idioma não muda.",
            "The layout you built will be replaced with the original one. The language stays the same.",
            "El diseño que creaste se sustituirá por el inicial. El idioma no cambia.",
            "La disposition que vous avez créée sera remplacée par celle d’origine. La langue ne change pas.",
            "Dein Layout wird durch das ursprüngliche ersetzt. Die Sprache bleibt gleich.",
            "Il layout che hai creato sarà sostituito da quello iniziale. La lingua non cambia."],
        .restore: ["Restaurar", "Reset", "Restaurar", "Rétablir", "Zurücksetzen", "Ripristina"],
        .cancel: ["Cancelar", "Cancel", "Cancelar", "Annuler", "Abbrechen", "Annulla"],
        .settingsAlert: ["Configurações do Mac Monitor", "Mac Monitor settings", "Ajustes de Mac Monitor", "Réglages de Mac Monitor", "Mac Monitor-Einstellungen", "Impostazioni di Mac Monitor"],
        .settingsCorrupted: [
            "O arquivo de configurações estava corrompido. O Mac Monitor voltou ao padrão e guardou o original em:\n%@",
            "The settings file was damaged. Mac Monitor went back to the defaults and kept the original at:\n%@",
            "El archivo de ajustes estaba dañado. Mac Monitor volvió a los valores por defecto y guardó el original en:\n%@",
            "Le fichier de réglages était endommagé. Mac Monitor a rétabli les réglages par défaut et conservé l’original ici :\n%@",
            "Die Einstellungsdatei war beschädigt. Mac Monitor nutzt wieder die Standardwerte und hat das Original hier gesichert:\n%@",
            "Il file delle impostazioni era danneggiato. Mac Monitor è tornato ai valori predefiniti e ha conservato l’originale in:\n%@"],
        .settingsUnreadable: [
            "Não foi possível ler as configurações, então as mudanças feitas agora não serão salvas.\n%@",
            "The settings could not be read, so changes made now will not be saved.\n%@",
            "No se pudieron leer los ajustes, así que los cambios de ahora no se guardarán.\n%@",
            "Impossible de lire les réglages : les modifications faites maintenant ne seront pas enregistrées.\n%@",
            "Die Einstellungen konnten nicht gelesen werden. Änderungen werden jetzt nicht gesichert.\n%@",
            "Impossibile leggere le impostazioni: le modifiche fatte ora non saranno salvate.\n%@"],
        .saveFailed: ["Não foi possível salvar as configurações", "The settings could not be saved", "No se pudieron guardar los ajustes", "Impossible d’enregistrer les réglages", "Die Einstellungen konnten nicht gesichert werden", "Impossibile salvare le impostazioni"],
        .edit: ["Editar", "Edit", "Edición", "Édition", "Bearbeiten", "Modifica"],
        .undo: ["Desfazer", "Undo", "Deshacer", "Annuler", "Widerrufen", "Annulla"],
        .redo: ["Refazer", "Redo", "Rehacer", "Rétablir", "Wiederholen", "Ripristina"],
        .cut: ["Recortar", "Cut", "Cortar", "Couper", "Ausschneiden", "Taglia"],
        .copy: ["Copiar", "Copy", "Copiar", "Copier", "Kopieren", "Copia"],
        .paste: ["Colar", "Paste", "Pegar", "Coller", "Einsetzen", "Incolla"],
        .selectAll: ["Selecionar tudo", "Select All", "Seleccionar todo", "Tout sélectionner", "Alles auswählen", "Seleziona tutto"],
        .window: ["Janela", "Window", "Ventana", "Fenêtre", "Fenster", "Finestra"],
        .close: ["Fechar", "Close", "Cerrar", "Fermer", "Schließen", "Chiudi"],
    ]

    static let metricTitles: [MetricID: [String]] = [
        .cpuTotal: ["CPU total", "Total CPU", "CPU total", "CPU total", "CPU gesamt", "CPU totale"],
        .cpuPerCore: ["CPU por núcleo", "CPU per core", "CPU por núcleo", "CPU par cœur", "CPU pro Kern", "CPU per core"],
        .cpuPerformance: ["Núcleos de performance", "Performance cores", "Núcleos de rendimiento", "Cœurs performance", "Performance-Kerne", "Core performance"],
        .cpuEfficiency: ["Núcleos de eficiência", "Efficiency cores", "Núcleos de eficiencia", "Cœurs efficacité", "Effizienz-Kerne", "Core efficienza"],
        .memoryUsed: ["Memória usada", "Memory used", "Memoria usada", "Mémoire utilisée", "Belegter Speicher", "Memoria usata"],
        .memoryPressure: ["Pressão de memória", "Memory pressure", "Presión de memoria", "Pression mémoire", "Speicherdruck", "Pressione memoria"],
        .memorySwap: ["Swap", "Swap", "Swap", "Swap", "Swap", "Swap"],
        .memoryComposition: ["Composição da memória", "Memory breakdown", "Composición de memoria", "Détail de la mémoire", "Speicheraufteilung", "Composizione memoria"],
        .networkDownload: ["Download", "Download", "Descarga", "Téléchargement", "Download", "Download"],
        .networkUpload: ["Upload", "Upload", "Subida", "Envoi", "Upload", "Upload"],
        .gpuUsage: ["Uso da GPU", "GPU usage", "Uso de GPU", "Utilisation GPU", "GPU-Auslastung", "Uso GPU"],
        .gpuMemory: ["Memória da GPU", "GPU memory", "Memoria de GPU", "Mémoire GPU", "GPU-Speicher", "Memoria GPU"],
        .diskRead: ["Leitura do disco", "Disk read", "Lectura del disco", "Lecture disque", "Lesen (SSD)", "Lettura disco"],
        .diskWrite: ["Escrita no disco", "Disk write", "Escritura del disco", "Écriture disque", "Schreiben (SSD)", "Scrittura disco"],
        .diskFree: ["Espaço livre", "Free space", "Espacio libre", "Espace libre", "Freier Speicherplatz", "Spazio libero"],
        .batteryCharge: ["Carga da bateria", "Battery charge", "Carga de la batería", "Charge batterie", "Batterieladung", "Carica batteria"],
        .batteryPower: ["Consumo de energia", "Power draw", "Consumo de energía", "Consommation", "Stromverbrauch", "Consumo energetico"],
        .batteryHealth: ["Saúde da bateria", "Battery health", "Salud de la batería", "État de la batterie", "Batteriezustand", "Stato batteria"],
        .batteryTime: ["Tempo restante", "Time remaining", "Tiempo restante", "Autonomie restante", "Restlaufzeit", "Tempo rimanente"],
        .temperatureChip: ["Chip (média)", "Chip (average)", "Chip (media)", "Puce (moyenne)", "Chip (Mittel)", "Chip (media)"],
        .temperatureChipMax: ["Chip (máxima)", "Chip (hottest)", "Chip (máxima)", "Puce (maximum)", "Chip (Maximum)", "Chip (massima)"],
        .temperatureBattery: ["Bateria (temp.)", "Battery (temp.)", "Batería (temp.)", "Batterie (temp.)", "Batterie (Temp.)", "Batteria (temp.)"],
        .temperatureSSD: ["SSD (temp.)", "SSD (temp.)", "SSD (temp.)", "SSD (temp.)", "SSD (Temp.)", "SSD (temp.)"],
        .networkBoth: ["Download e upload", "Download and upload", "Descarga y subida", "Réception et envoi", "Down- und Upload", "Download e upload"],
    ]

    static let metricLabels: [MetricID: [String]] = [
        .cpuTotal: ["CPU", "CPU", "CPU", "CPU", "CPU", "CPU"],
        .cpuPerCore: ["CPU", "CPU", "CPU", "CPU", "CPU", "CPU"],
        .cpuPerformance: ["CPU-P", "CPU-P", "CPU-P", "CPU-P", "CPU-P", "CPU-P"],
        .cpuEfficiency: ["CPU-E", "CPU-E", "CPU-E", "CPU-E", "CPU-E", "CPU-E"],
        .memoryUsed: ["MEM", "MEM", "MEM", "MEM", "MEM", "MEM"],
        .memoryPressure: ["PRES", "PRES", "PRES", "PRES", "PRES", "PRES"],
        .memorySwap: ["SWAP", "SWAP", "SWAP", "SWAP", "SWAP", "SWAP"],
        .memoryComposition: ["MEM", "MEM", "MEM", "MEM", "MEM", "MEM"],
        .networkDownload: ["DOWN", "DOWN", "BAJ", "RÉC", "DOWN", "DOWN"],
        .networkUpload: ["UP", "UP", "SUB", "ENV", "UP", "UP"],
        .gpuUsage: ["GPU", "GPU", "GPU", "GPU", "GPU", "GPU"],
        .gpuMemory: ["GMEM", "GMEM", "GMEM", "GMEM", "GMEM", "GMEM"],
        .diskRead: ["LEIT", "READ", "LEC", "LECT", "LES", "LETT"],
        .diskWrite: ["ESCR", "WRITE", "ESC", "ÉCR", "SCHR", "SCRI"],
        .diskFree: ["LIVRE", "FREE", "LIBRE", "LIBRE", "FREI", "LIBERO"],
        .batteryCharge: ["BAT", "BAT", "BAT", "BAT", "BAT", "BAT"],
        .batteryPower: ["CONS", "PWR", "CONS", "CONS", "WATT", "CONS"],
        .batteryHealth: ["SAÚDE", "HEALTH", "SALUD", "ÉTAT", "ZUST", "STATO"],
        .batteryTime: ["RESTA", "LEFT", "QUEDA", "RESTE", "REST", "RESTA"],
        .temperatureChip: ["CHIP", "CHIP", "CHIP", "PUCE", "CHIP", "CHIP"],
        .temperatureChipMax: ["MÁX", "MAX", "MÁX", "MAX", "MAX", "MAX"],
        .temperatureBattery: ["BAT", "BAT", "BAT", "BAT", "BAT", "BAT"],
        .temperatureSSD: ["SSD", "SSD", "SSD", "SSD", "SSD", "SSD"],
        .networkBoth: ["REDE", "NET", "RED", "RÉS", "NETZ", "RETE"],
    ]

    static let groupTitles: [MetricGroup: [String]] = [
        .cpu: ["CPU", "CPU", "CPU", "CPU", "CPU", "CPU"],
        .memory: ["Memória", "Memory", "Memoria", "Mémoire", "Speicher", "Memoria"],
        .gpu: ["GPU", "GPU", "GPU", "GPU", "GPU", "GPU"],
        .network: ["Rede", "Network", "Red", "Réseau", "Netzwerk", "Rete"],
        .disk: ["Disco", "Disk", "Disco", "Disque", "Festplatte", "Disco"],
        .battery: ["Bateria", "Battery", "Batería", "Batterie", "Batterie", "Batteria"],
        .temperature: ["Temperatura", "Temperature", "Temperatura", "Température", "Temperatur", "Temperatura"],
    ]

    static let chartTitles: [ChartKind: [String]] = [
        .line: ["Linha", "Line", "Línea", "Ligne", "Linie", "Linea"],
        .bars: ["Barras", "Bars", "Barras", "Barres", "Balken", "Barre"],
        .ring: ["Anel", "Ring", "Anillo", "Anneau", "Ring", "Anello"],
        .stacked: ["Empilhada", "Stacked", "Apilada", "Empilée", "Gestapelt", "In pila"],
        .number: ["Só número", "Number", "Número", "Nombre", "Zahl", "Numero"],
    ]

    static let themeTitles: [BlockTheme: [String]] = [
        .automatic: ["Automático", "Automatic", "Automático", "Automatique", "Automatisch", "Automatico"],
        .light: ["Claro", "Light", "Claro", "Clair", "Hell", "Chiaro"],
        .dark: ["Escuro", "Dark", "Oscuro", "Sombre", "Dunkel", "Scuro"],
        .black: ["Preto", "Black", "Negro", "Noir", "Schwarz", "Nero"],
        .graphite: ["Grafite", "Graphite", "Grafito", "Graphite", "Graphit", "Grafite"],
        .ocean: ["Oceano", "Ocean", "Océano", "Océan", "Ozean", "Oceano"],
        .forest: ["Floresta", "Forest", "Bosque", "Forêt", "Wald", "Foresta"],
        .sunset: ["Pôr do sol", "Sunset", "Atardecer", "Crépuscule", "Abendrot", "Tramonto"],
        .grape: ["Uva", "Grape", "Uva", "Raisin", "Traube", "Uva"],
        .rose: ["Rosa", "Rose", "Rosa", "Rose", "Rosé", "Rosa"],
    ]

    static let labelTitles: [LabelStyle: [String]] = [
        .none: ["Nenhuma", "None", "Ninguna", "Aucune", "Keine", "Nessuna"],
        .icon: ["Ícone", "Icon", "Icono", "Icône", "Symbol", "Icona"],
        .text: ["Texto", "Text", "Texto", "Texte", "Text", "Testo"],
    ]

    /// Cores oferecidas como amostra, na ordem em que aparecem.
    static let colorNames: KeyValuePairs<String, [String]> = [
        "#0A84FF": ["Azul", "Blue", "Azul", "Bleu", "Blau", "Blu"],
        "#30D158": ["Verde", "Green", "Verde", "Vert", "Grün", "Verde"],
        "#FFD60A": ["Amarelo", "Yellow", "Amarillo", "Jaune", "Gelb", "Giallo"],
        "#FF9F0A": ["Laranja", "Orange", "Naranja", "Orange", "Orange", "Arancione"],
        "#FF453A": ["Vermelho", "Red", "Rojo", "Rouge", "Rot", "Rosso"],
        "#BF5AF2": ["Roxo", "Purple", "Morado", "Violet", "Violett", "Viola"],
        "#64D2FF": ["Azul-claro", "Light blue", "Azul claro", "Bleu clair", "Hellblau", "Azzurro"],
    ]

    public static let swatches = colorNames.map(\.key)

    public func colorName(_ hex: String) -> String { Self.colorNames.first { $0.key == hex }?.value[column] ?? hex }

    /// Todas as tabelas, para conferência nos testes.
    static var allRows: [[(name: String, row: [String])]] {
        [table.map { ($0.key.rawValue, $0.value) }, metricTitles.map { ($0.key.rawValue, $0.value) },
         metricLabels.map { ($0.key.rawValue, $0.value) }, groupTitles.map { ($0.key.rawValue, $0.value) },
         chartTitles.map { ($0.key.rawValue, $0.value) }, colorNames.map { ($0.key, $0.value) }, labelTitles.map { ($0.key.rawValue, $0.value) },
         themeTitles.map { ($0.key.rawValue, $0.value) }]
    }
}
