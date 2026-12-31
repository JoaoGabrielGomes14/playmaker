import 'package:material_ui/material_ui.dart';
import 'clinic.dart';
import 'phrases.dart';
import 'texts.dart';
import 'words.dart';

enum Language {
  english('English', Locale('en')),
  portuguese('Português (Portugal)', Locale('pt', 'PT')),
  chinese('简体中文', Locale('zh', 'CN')),
  german('Deutsch', Locale('de')),
  russian('Русский', Locale('ru'));

  const Language(this.label, this.locale);
  final String label;
  final Locale locale;
  static Language fromCode(String code) => values.firstWhere(
    (v) => v.locale.languageCode == code,
    orElse: () => english,
  );

  String tr(String key, [Object? first, Object? second]) {
    final value = this == english
        ? key
        : (_strings[key] ??
                  texts[key] ??
                  clinic[key] ??
                  phrases[key] ??
                  moveWords[key])?[index - 1] ??
              key;
    if (first == null) return value;
    return value.replaceAllMapped(
      RegExp(r'\{([01])\}'),
      (m) => (m[1] == '0' ? first : second).toString(),
    );
  }

  String count(int n, {bool slides = false}) {
    String form(String one, String many) => n == 1 ? one : many;
    String ru(String one, String few, String many) {
      if (n % 100 >= 11 && n % 100 <= 14) return many;
      return switch (n % 10) {
        1 => one,
        2 || 3 || 4 => few,
        _ => many,
      };
    }

    final noun = switch (this) {
      english => slides ? form('slide', 'slides') : form('play', 'plays'),
      portuguese =>
        slides
            ? form('diapositivo', 'diapositivos')
            : form('jogada', 'jogadas'),
      chinese => slides ? '页' : '个战术',
      german =>
        slides ? form('Folie', 'Folien') : form('Spielzug', 'Spielzüge'),
      russian =>
        slides
            ? ru('слайд', 'слайда', 'слайдов')
            : ru('комбинация', 'комбинации', 'комбинаций'),
    };
    return '$n $noun';
  }
}

extension Translation on BuildContext {
  Language get language =>
      Language.fromCode(Localizations.localeOf(this).languageCode);
  String tr(String key, [Object? first, Object? second]) =>
      language.tr(key, first, second);

  /// A text that names controls as [Finish] says what each is called in this
  /// language, so a guide always matches the buttons.
  String told(String key) =>
      tr(key).replaceAllMapped(RegExp(r'\[([^\]]+)\]'), (m) => tr(m[1]!));
}

// English UI keys, then Portuguese, Simplified Chinese, German and Russian.
// Interpolate coach text only after looking up the template.
/// Whether a text has been translated.
bool knows(String key) =>
    _strings.containsKey(key) ||
    texts.containsKey(key) ||
    clinic.containsKey(key) ||
    phrases.containsKey(key) ||
    moveWords.containsKey(key);

const _strings = <String, List<String>>{
  "Language": ["Idioma", "语言", "Sprache", "Язык"],
  "About": ["Sobre", "关于", "Über Playmaker", "О приложении"],
  "Made by": ["Criado por", "作者", "Entwickelt von", "Автор"],
  "Movement data": [
    "Dados de movimento",
    "动作数据",
    "Bewegungsdaten",
    "Данные движений",
  ],
  "Options": ["Opções", "设置", "Einstellungen", "Настройки"],
  "Share all plays": [
    "Partilhar todas as jogadas",
    "分享全部战术",
    "Alle Spielzüge teilen",
    "Поделиться всеми комбинациями",
  ],
  "System theme": ["Tema do sistema", "跟随系统", "Systemdesign", "Как в системе"],
  "Light": ["Claro", "浅色", "Hell", "Светлая"],
  "Dark": ["Escuro", "深色", "Dunkel", "Тёмная"],
  "Defaults for new plays": [
    "Predefinições de novas jogadas",
    "新战术默认设置",
    "Neue Spielzüge einrichten",
    "Настройки новых комбинаций",
  ],
  "How it works": ["Como funciona", "使用说明", "So geht’s", "Как пользоваться"],
  "All plays": ["Todas as jogadas", "全部战术", "Alle Spielzüge", "Все комбинации"],
  "Starred": ["Favoritas", "收藏", "Favoriten", "Избранное"],
  "Half court": ["Meio campo", "半场", "Halbfeld", "Полполя"],
  "Full court": ["Campo inteiro", "全场", "Ganzfeld", "Всё поле"],
  "Saved on this device": [
    "Neste dispositivo",
    "已保存在此设备上",
    "Lokal gespeichert",
    "На устройстве",
  ],
  "New play": ["Nova jogada", "新建战术", "Neuer Spielzug", "Новая комбинация"],
  "Import": ["Importar", "导入", "Importieren", "Импорт"],
  "Search plays": [
    "Pesquisar jogadas",
    "搜索战术",
    "Spielzüge suchen",
    "Поиск комбинаций",
  ],
  "Last edited": [
    "Última edição",
    "最近编辑",
    "Zuletzt bearbeitet",
    "По изменению",
  ],
  "Most slides": [
    "Mais diapositivos",
    "按页数",
    "Meiste Folien",
    "По числу слайдов",
  ],
  "Clear": ["Limpar", "清除", "Leeren", "Очистить"],
  "Sort plays": ["Ordenar jogadas", "排序", "Spielzüge sortieren", "Сортировка"],
  "Grid view": ["Grelha", "网格视图", "Rasteransicht", "Сетка"],
  "List view": ["Lista", "列表视图", "Listenansicht", "Список"],
  "No matching plays": [
    "Sem resultados",
    "没有匹配的战术",
    "Keine Treffer",
    "Ничего не найдено",
  ],
  "No plays here yet": [
    "Ainda sem jogadas",
    "暂无战术",
    "Noch keine Spielzüge",
    "Здесь пока пусто",
  ],
  "Try another name": [
    "Tente outro nome",
    "请尝试其他名称",
    "Anderen Namen suchen",
    "Попробуйте другое название",
  ],
  "New play starts one": [
    "Escolha Nova jogada",
    "选择“新建战术”开始",
    "Mit „Neuer Spielzug“ beginnen",
    "Выберите «Новая комбинация»",
  ],
  "Play options": [
    "Opções da jogada",
    "战术选项",
    "Spielzugoptionen",
    "Параметры комбинации",
  ],
  "Unstar": [
    "Remover das favoritas",
    "取消收藏",
    "Aus Favoriten entfernen",
    "Убрать из избранного",
  ],
  "Star": [
    "Adicionar às favoritas",
    "收藏",
    "Zu Favoriten hinzufügen",
    "В избранное",
  ],
  "Play animation": [
    "Reproduzir animação",
    "播放动画",
    "Animation abspielen",
    "Воспроизвести анимацию",
  ],
  "Duplicate": ["Duplicar", "创建副本", "Duplizieren", "Дублировать"],
  "copy": ["cópia", "副本", "Kopie", "копия"],
  "Delete play": [
    "Eliminar jogada",
    "删除战术",
    "Spielzug löschen",
    "Удалить комбинацию",
  ],
  "Delete play?": [
    "Eliminar jogada?",
    "删除战术？",
    "Spielzug löschen?",
    "Удалить комбинацию?",
  ],
  "Remove “{0}” from this device?": [
    "Eliminar «{0}» deste dispositivo?",
    "从此设备删除“{0}”？",
    "„{0}“ von diesem Gerät löschen?",
    "Удалить «{0}» с устройства?",
  ],
  "Cancel": ["Cancelar", "取消", "Abbrechen", "Отмена"],
  "Delete": ["Eliminar", "删除", "Löschen", "Удалить"],
  "Save": ["Guardar", "保存", "Speichern", "Сохранить"],
  "Done": ["Concluído", "完成", "Fertig", "Готово"],
  "Apply": ["Aplicar", "应用", "Anwenden", "Применить"],
  "Edit play": [
    "Editar jogada",
    "编辑战术",
    "Spielzug bearbeiten",
    "Изменить комбинацию",
  ],
  "Name": ["Nome", "名称", "Name", "Название"],
  "Name (optional)": [
    "Nome (opcional)",
    "名称（可选）",
    "Name (optional)",
    "Название (необязательно)",
  ],
  "Description (optional)": [
    "Descrição (opcional)",
    "说明（可选）",
    "Beschreibung (optional)",
    "Описание (необязательно)",
  ],
  "Your picture": ["A sua imagem", "自定义图片", "Eigenes Bild", "Своё фото"],
  "Floor": ["Piso", "地板", "Boden", "Покрытие"],
  "Plain color": ["Cor lisa", "纯色", "Einfarbig", "Однотонное"],
  "Wood": ["Madeira", "木地板", "Holz", "Паркет"],
  "Choose another picture": [
    "Escolher outra imagem",
    "选择其他图片",
    "Anderes Bild wählen",
    "Выбрать другое фото",
  ],
  "Court color": ["Cor do campo", "球场颜色", "Feldfarbe", "Цвет площадки"],
  "Players in uniform": [
    "Jogadores com equipamento",
    "球衣球员模型",
    "Spieler im Trikot",
    "Игроки в форме",
  ],
  "Classic": ["Clássico", "经典", "Klassisch", "Классический"],
  "Cinema": ["Cinema", "影院", "Kino", "Кино"],
  "Stands and fans": [
    "Bancadas e adeptos",
    "看台和观众",
    "Tribünen und Fans",
    "Трибуны и болельщики",
  ],
  "Energy wall on screens": [
    "Parede de energia nos bloqueios",
    "掩护时显示能量墙",
    "Energiewand bei Blöcken",
    "Энергетическая стена при заслонах",
  ],
  "Footwork": ["Trabalho de pés", "脚步训练", "Fußarbeit", "Работа ног"],
  "New move": ["Novo movimento", "新建动作", "Neue Bewegung", "Новое движение"],
  "My moves": [
    "Os meus movimentos",
    "我的动作",
    "Meine Bewegungen",
    "Мои движения",
  ],
  "Slide name": [
    "Nome do diapositivo",
    "步骤名称",
    "Folienname",
    "Название слайда",
  ],
  "Note": ["Nota", "备注", "Notiz", "Заметка"],
  "Description": ["Descrição", "说明", "Beschreibung", "Описание"],
  "All": ["Todos", "全部", "Alle", "Все"],
  "Move options": [
    "Opções do movimento",
    "动作选项",
    "Bewegungsoptionen",
    "Параметры движения",
  ],
  "Move details": [
    "Detalhes do movimento",
    "动作详情",
    "Bewegungsdetails",
    "Описание движения",
  ],
  "Update this move?": [
    "Atualizar este movimento?",
    "更新此动作？",
    "Diese Bewegung aktualisieren?",
    "Обновить это движение?",
  ],
  "Share move": [
    "Partilhar movimento",
    "分享动作",
    "Bewegung teilen",
    "Поделиться движением",
  ],
  "Current view": ["Vista atual", "当前视角", "Aktuelle Ansicht", "Текущий вид"],
  "Footprints": ["Pegadas", "脚印", "Fußspuren", "Следы"],
  "Export MP4": ["Exportar MP4", "导出 MP4", "MP4 exportieren", "Экспорт MP4"],
  "Video preview": [
    "Pré-visualização do vídeo",
    "视频预览",
    "Videovorschau",
    "Предпросмотр видео",
  ],
  "Front": ["Frente", "正面", "Vorne", "Спереди"],
  "Feet": ["Pés", "脚部", "Füße", "Стопы"],
  "Side": ["Lado", "侧面", "Seite", "Сбоку"],
  "Behind": ["Trás", "背面", "Hinten", "Сзади"],
  "Above": ["Topo", "俯视", "Oben", "Сверху"],
  "Zoom out": ["Afastar", "缩小", "Verkleinern", "Отдалить"],
  "Zoom in": ["Aproximar", "放大", "Vergrößern", "Приблизить"],
  "Guides": ["Guias", "标记", "Hilfen", "Метки"],
  "Defender": ["Defensor", "防守者", "Verteidiger", "Защитник"],
  "Mirror": ["Espelhar", "镜像", "Spiegeln", "Отразить"],
  "Repeat": ["Repetir", "循环", "Schleife", "Повтор"],
  "Previous step": [
    "Passo anterior",
    "上一步",
    "Voriger Schritt",
    "Предыдущий шаг",
  ],
  "Next step": ["Passo seguinte", "下一步", "Nächster Schritt", "Следующий шаг"],
  "Speed": ["Velocidade", "速度", "Tempo", "Скорость"],
  "When to use it": [
    "Quando usar",
    "适用时机",
    "Wann einsetzen",
    "Когда применять",
  ],
  "Key point": ["Ponto-chave", "要点", "Wichtig", "Главное"],
  "Common mistake": ["Erro comum", "常见错误", "Häufiger Fehler", "Частая ошибка"],
  "Drag to orbit \u00b7 Pinch or scroll to zoom": [
    "Arraste para rodar · Aproxime com dois dedos ou com a roda",
    "拖动旋转，双指或滚轮缩放",
    "Ziehen zum Drehen · Mit zwei Fingern oder dem Mausrad zoomen",
    "Поворот перетаскиванием · Масштаб двумя пальцами или колёсиком",
  ],
  "Copy & edit": [
    "Copiar e editar",
    "复制并编辑",
    "Kopie bearbeiten",
    "Изменить копию",
  ],
  "Edit": ["Editar", "编辑", "Bearbeiten", "Изменить"],
  "Toe marks from the starting centre. Positive x goes right and up goes toward the basket.": [
    "Posições das pontas dos pés a partir do centro inicial. O eixo x aponta para a direita e o eixo vertical para o cesto.",
    "以初始中心为原点设置脚尖位置。x 正方向朝右，上方为篮筐方向。",
    "Zehenspitzen relativ zur Startmitte. Positive x-Werte zeigen nach rechts, nach oben geht es zum Korb.",
    "Носки относительно начального центра. Ось x направлена вправо, вверх — к кольцу.",
  ],
  "Body °": ["Corpo °", "身体 °", "Körper °", "Тело °"],
  "Turn °": ["Rotação °", "转身 °", "Drehung °", "Поворот °"],
  "Right %": ["Dir. %", "右脚 %", "Rechts %", "Правая %"],
  "Bend %": ["Flexão %", "屈膝 %", "Beuge %", "Сгиб %"],
  "Lift (cm)": ["Altura (cm)", "高度 (cm)", "Höhe (cm)", "Подъём (см)"],
  "Time (s)": ["Tempo (s)", "时长 (s)", "Dauer (s)", "Время (с)"],
  "Precise values": [
    "Valores exatos",
    "精确数值",
    "Genaue Werte",
    "Точные значения",
  ],
  "Drag a shoe or tap to place it \u00b7 Basket \u2191": [
    "Arraste o pé ou toque para o colocar · Cesto ↑",
    "拖动鞋子或点按放置 · 篮筐 ↑",
    "Schuh ziehen oder Ziel antippen · Korb ↑",
    "Перетащите стопу или укажите место · Кольцо ↑",
  ],
  "Left": ["Esq.", "左", "Links", "Левая"],
  "Right": ["Dir.", "右", "Rechts", "Правая"],
  "Planted": ["Apoiado", "着地", "Am Boden", "На полу"],
  "Pivot": ["Eixo", "中枢脚", "Pivotfuß", "Опорная"],
  "Lifted": ["Elevado", "抬起", "In der Luft", "Поднята"],
  "Lift": ["Altura", "抬高", "Höhe", "Высота"],
  "Body": ["Corpo", "身体", "Körper", "Тело"],
  "Weight": ["Peso", "重心", "Gewicht", "Вес"],
  "Stance": ["Postura", "姿势", "Haltung", "Стойка"],
  "Low": ["Baixa", "低", "Tief", "Низкая"],
  "Tall": ["Alta", "高", "Hoch", "Высокая"],
  "Set": ["Firme", "稳", "Stabil", "Средняя"],
  "Shoulders": ["Ombros", "肩部", "Schultern", "Плечи"],
  "Chest": ["Peito", "胸前", "Brust", "У груди"],
  "Hip": ["Anca", "髋部", "Hüfte", "У бедра"],
  "Shot fake": [
    "Finta de lançamento",
    "投篮假动作",
    "Wurftäuschung",
    "Финт на бросок",
  ],
  "Sweep": ["Varrimento", "扫球", "Tief durchziehen", "Пронос снизу"],
  "Hook": ["Gancho", "勾手", "Hakenwurf", "Крюк"],
  "Release": ["Soltar", "出手", "Abwurf", "Выпуск"],
  "No ball": ["Sem bola", "无球", "Ohne Ball", "Без мяча"],
  "Gather": ["Controlo", "收球", "Ballaufnahme", "Фиксация мяча"],
  "Set shot": ["Preparar lançamento", "举球", "Wurfansatz", "Подготовка броска"],
  "Guard": ["Defender", "防守", "Verteidigen", "Защита"],
  "Layup release": [
    "Lançar na passada",
    "上篮出手",
    "Korbleger",
    "Бросок в движении",
  ],
  "Shooting hand": ["Mão de lançamento", "投篮手", "Wurfhand", "Бросковая рука"],
  "Time": ["Tempo", "时间", "Dauer", "Время"],
  "Post": ["Poste", "低位", "Postspiel", "Игра в посте"],
  "Counters": ["Respostas", "反制", "Konter", "Контрприёмы"],
  "Face up": ["De frente", "面筐", "Frontal", "Лицом к кольцу"],
  "Stops": ["Paragens", "急停", "Stopps", "Остановки"],
  "Finishing": ["Finalização", "终结", "Abschlüsse", "Завершение"],
  "Step {0}": ["Passo {0}", "第 {0} 步", "Schritt {0}", "Шаг {0}"],
  "Arms": ["Braços", "手臂", "Arme", "Руки"],
  "Attackers": ["Atacantes", "进攻球员", "Angreifer", "Нападающие"],
  "Defenders": ["Defensores", "防守球员", "Verteidiger", "Защитники"],
  "Plays you already have keep their own look.": [
    "As jogadas existentes mantêm o aspeto atual.",
    "已有战术的外观保持不变。",
    "Vorhandene Spielzüge bleiben unverändert.",
    "Вид существующих комбинаций не изменится.",
  ],
  "Slide notes": [
    "Notas do diapositivo",
    "页面备注",
    "Foliennotizen",
    "Заметки к слайду",
  ],
  "Playbook": ["Livro de jogadas", "战术本", "Spielbuch", "Сборник комбинаций"],
  "Undo": ["Anular", "撤销", "Rückgängig", "Отменить"],
  "Redo": ["Refazer", "重做", "Wiederholen", "Повторить"],
  "More": ["Mais", "更多", "Mehr", "Ещё"],
  "Select": ["Selecionar", "选择", "Auswahl", "Выбор"],
  "Attack": ["Ataque", "进攻", "Angriff", "Атака"],
  "Defense": ["Defesa", "防守", "Abwehr", "Защита"],
  "Ball": ["Bola", "篮球", "Ball", "Мяч"],
  "Cone": ["Cone", "标志筒", "Kegel", "Конус"],
  "Coach": ["Treinador", "教练", "Trainer", "Тренер"],
  "Marker": ["Marcador", "标记", "Markierung", "Метка"],
  "Move": ["Corte", "跑位", "Laufweg", "Рывок"],
  "Dribble": ["Drible", "运球", "Dribbling", "Ведение"],
  "Pass": ["Passe", "传球", "Pass", "Передача"],
  "Screen": ["Bloqueio", "掩护", "Block", "Заслон"],
  "Handoff": ["Mão a mão", "手递手", "Übergabe", "Из рук в руки"],
  "Shot": ["Lançamento", "投篮", "Wurf", "Бросок"],
  "Steady arms": ["Braços fixos", "固定手臂", "Ruhige Arme", "Руки неподвижны"],
  "Active arms": ["Braços ativos", "主动挥臂", "Aktive Arme", "Активные руки"],
  "Normal pass": ["Passe normal", "普通传球", "Normaler Pass", "Обычная передача"],
  "Bounce pass": ["Passe picado", "击地传球", "Bodenpass", "Передача с отскоком"],
  "Jump shot": [
    "Lançamento em suspensão",
    "跳投",
    "Sprungwurf",
    "Бросок в прыжке",
  ],
  "Layup": ["Lançamento na passada", "上篮", "Korbleger", "Бросок в движении"],
  "Playback speed": [
    "Velocidade de reprodução",
    "播放速度",
    "Wiedergabetempo",
    "Скорость воспроизведения",
  ],
  "Transition speed": [
    "Velocidade de transição",
    "过渡速度",
    "Übergangstempo",
    "Скорость перехода",
  ],
  "Slide options": [
    "Opções do diapositivo",
    "页面选项",
    "Folienoptionen",
    "Настройки слайда",
  ],
  "Delete slide": [
    "Eliminar diapositivo",
    "删除页面",
    "Folie löschen",
    "Удалить слайд",
  ],
  "Delete slide?": [
    "Eliminar diapositivo?",
    "删除页面？",
    "Folie löschen?",
    "Удалить слайд?",
  ],
  "Remove slide {0} from this play?": [
    "Eliminar o diapositivo {0} desta jogada?",
    "从此战术删除第 {0} 页？",
    "Folie {0} aus diesem Spielzug entfernen?",
    "Удалить слайд {0} из комбинации?",
  ],
  "Add slide": [
    "Adicionar diapositivo",
    "添加页面",
    "Folie hinzufügen",
    "Добавить слайд",
  ],
  "Move earlier": ["Mover para trás", "前移", "Nach vorne", "Переместить раньше"],
  "Move later": [
    "Mover para a frente",
    "后移",
    "Nach hinten",
    "Переместить позже",
  ],
  "Player style": ["Estilo do jogador", "球员样式", "Spielerstil", "Вид игрока"],
  "Number": ["Número", "号码", "Nummer", "Номер"],
  "Regular": ["Normal", "常规", "Normal", "Обычный"],
  "Bold": ["Negrito", "粗体", "Fett", "Жирный"],
  "Italic": ["Itálico", "斜体", "Kursiv", "Курсив"],
  "Circle": ["Círculo", "圆形", "Kreis", "Круг"],
  "Square": ["Quadrado", "方形", "Quadrat", "Квадрат"],
  "Diamond": ["Losango", "菱形", "Raute", "Ромб"],
  "Drop ball": ["Largar a bola", "放下球", "Ball ablegen", "Оставить мяч"],
  "Give ball": ["Dar a bola", "持球", "Ball geben", "Дать мяч"],
  "Rotate defender": [
    "Rodar defensor",
    "旋转防守球员",
    "Verteidiger drehen",
    "Повернуть защитника",
  ],
  "Rotate attacker": [
    "Rodar atacante",
    "旋转进攻球员",
    "Angreifer drehen",
    "Повернуть нападающего",
  ],
  "Curve": ["Curva", "曲线", "Kurve", "Кривая"],
  "Straight": ["Reta", "直线", "Gerade", "Прямая"],
  "Add control point": [
    "Adicionar ponto de controlo",
    "添加控制点",
    "Kontrollpunkt hinzufügen",
    "Добавить точку",
  ],
  "Remove control point": [
    "Remover ponto de controlo",
    "移除控制点",
    "Kontrollpunkt entfernen",
    "Удалить точку",
  ],
  "Last point": ["Último ponto", "上一个点", "Letzter Punkt", "Последняя точка"],
  "Finish": ["Terminar", "结束", "Abschließen", "Завершить"],
  "Tap the next point": [
    "Toque no ponto seguinte",
    "点按下一个点",
    "Nächsten Punkt antippen",
    "Нажмите следующую точку",
  ],
  "Tap the player with the ball": [
    "Toque no jogador com bola",
    "点按持球球员",
    "Ballführer antippen",
    "Нажмите на игрока с мячом",
  ],
  "Tap the player who moves": [
    "Toque no jogador que se move",
    "点按移动的球员",
    "Laufenden Spieler antippen",
    "Выберите движущегося игрока",
  ],
  "Drag players, or tap a line to edit it": [
    "Arraste os jogadores ou toque numa linha para a editar",
    "拖动球员，或点按线条进行编辑",
    "Spieler ziehen oder Linie zum Bearbeiten antippen",
    "Перетащите игрока или нажмите на линию для правки",
  ],
  "Tap to place {0}": [
    "Toque para colocar → {0}",
    "点按放置{0}",
    "Zum Platzieren antippen → {0}",
    "Нажмите для размещения → {0}",
  ],
  "Delete selection": [
    "Eliminar seleção",
    "删除所选项",
    "Auswahl löschen",
    "Удалить выделенное",
  ],
  "Play": ["Ver", "播放", "Start", "Пуск"],
  "Animate": ["Animar", "3D 动画", "3D-Ansicht", "Анимация"],
  "Slide {0} of {1}": [
    "Diapositivo {0} de {1}",
    "第 {0} 页，共 {1} 页",
    "Folie {0} von {1}",
    "Слайд {0} из {1}",
  ],
  "Close": ["Fechar", "关闭", "Schließen", "Закрыть"],
  "Restart": ["Recomeçar", "重新开始", "Neu starten", "Сначала"],
  "Pause": ["Pausa", "暂停", "Pause", "Пауза"],
  "Camera": ["Câmara", "视角", "Kamera", "Камера"],
  "Play in 2D": ["Ver em 2D", "以 2D 播放", "In 2D abspielen", "Показать в 2D"],
  "Start on a player.": [
    "Comece num jogador.",
    "请从球员开始。",
    "Bei einem Spieler beginnen.",
    "Начните с игрока.",
  ],
  "Start from the player with the ball.": [
    "Comece no jogador com bola.",
    "请从持球球员开始。",
    "Beim Ballführer beginnen.",
    "Начните с игрока с мячом.",
  ],
  "Finish the line first.": [
    "Termine primeiro a linha.",
    "请先完成线条。",
    "Erst die Linie abschließen.",
    "Сначала завершите линию.",
  ],
  "Move everyone into the upper half first.": [
    "Mova todos para a metade superior.",
    "请先将所有人移到上半场。",
    "Erst alle in die obere Hälfte bewegen.",
    "Сначала переместите всех на верхнюю половину.",
  ],
  "Share": ["Partilhar", "分享", "Teilen", "Поделиться"],
  "Share “{0}”": [
    "Partilhar «{0}»",
    "分享“{0}”",
    "„{0}“ teilen",
    "Поделиться «{0}»",
  ],
  "Share play": [
    "Partilhar jogada",
    "分享战术",
    "Spielzug teilen",
    "Поделиться комбинацией",
  ],
  "A Playmaker file that another device can open and edit": [
    "Um ficheiro do Playmaker que pode editar noutro dispositivo",
    "可在其他设备上打开和编辑的 Playmaker 文件",
    "Eine Playmaker-Datei zum Bearbeiten auf einem anderen Gerät",
    "Файл Playmaker для редактирования на другом устройстве",
  ],
  "Share animation": [
    "Partilhar animação",
    "分享动画",
    "Animation teilen",
    "Поделиться анимацией",
  ],
  "A video anyone can watch, in chat or on a computer": [
    "Um vídeo para ver numa conversa ou no computador",
    "可在聊天中或电脑上观看的视频",
    "Ein Video für den Chat oder Computer",
    "Видео для просмотра в чате или на компьютере",
  ],
  "Which animation?": [
    "Qual a animação?",
    "选择动画类型",
    "Welche Animation?",
    "Какую анимацию выбрать?",
  ],
  "2D animation": ["Animação 2D", "2D 动画", "2D-Animation", "2D-анимация"],
  "3D animation": ["Animação 3D", "3D 动画", "3D-Animation", "3D-анимация"],
  "The court from above, as you drew it": [
    "O campo visto de cima, como o desenhou",
    "从上方查看绘制的战术",
    "Das gezeichnete Spielfeld von oben",
    "Вид на схему площадки сверху",
  ],
  "Players acting it out, seen from any side": [
    "Veja os jogadores em ação de qualquer ângulo",
    "从任意角度观看球员演练",
    "Spieler in Aktion aus jedem Blickwinkel",
    "Действия игроков с любого ракурса",
  ],
  "Making the video": [
    "A criar o vídeo",
    "正在生成视频",
    "Video wird erstellt",
    "Создание видео",
  ],
  "Video saved as {0}": [
    "Vídeo guardado em {0}",
    "视频已保存至 {0}",
    "Video gespeichert unter {0}",
    "Видео сохранено в {0}",
  ],
  "Save for another device": [
    "Guardar para outro dispositivo",
    "保存到其他设备",
    "Für anderes Gerät speichern",
    "Сохранить для другого устройства",
  ],
  "Save the video": [
    "Guardar vídeo",
    "保存视频",
    "Video speichern",
    "Сохранить видео",
  ],
  "Watch from where?": [
    "De que ângulo?",
    "选择视角",
    "Welcher Blickwinkel?",
    "Откуда смотреть?",
  ],
  "Make video": ["Criar vídeo", "生成视频", "Video erstellen", "Создать видео"],
  "Top left corner": [
    "Canto superior esquerdo",
    "左上角",
    "Oben links",
    "Слева вверху",
  ],
  "Left baseline corner": [
    "Canto esquerdo da linha final",
    "底线左角",
    "Grundlinie links",
    "Слева у лицевой",
  ],
  "Below the top hoop": [
    "Sob o cesto superior",
    "上方篮下",
    "Unter dem oberen Korb",
    "Под верхним кольцом",
  ],
  "Below the hoop": ["Sob o cesto", "篮下", "Unter dem Korb", "Под кольцом"],
  "Top right corner": [
    "Canto superior direito",
    "右上角",
    "Oben rechts",
    "Справа вверху",
  ],
  "Right baseline corner": [
    "Canto direito da linha final",
    "底线右角",
    "Grundlinie rechts",
    "Справа у лицевой",
  ],
  "Half court, left side": [
    "Meio campo à esquerda",
    "中线左侧",
    "Mittellinie links",
    "У центра слева",
  ],
  "Left sideline": [
    "Linha lateral esquerda",
    "左边线",
    "Seitenlinie links",
    "Левая боковая",
  ],
  "Half court, right side": [
    "Meio campo à direita",
    "中线右侧",
    "Mittellinie rechts",
    "У центра справа",
  ],
  "Right sideline": [
    "Linha lateral direita",
    "右边线",
    "Seitenlinie rechts",
    "Правая боковая",
  ],
  "Bottom left corner": [
    "Canto inferior esquerdo",
    "左下角",
    "Unten links",
    "Слева внизу",
  ],
  "Left halfway corner": [
    "Meio campo, canto esquerdo",
    "中线左角",
    "Linke Ecke der Mittellinie",
    "Левый угол у центра",
  ],
  "Below the bottom hoop": [
    "Sob o cesto inferior",
    "下方篮下",
    "Unter dem unteren Korb",
    "Под нижним кольцом",
  ],
  "Half court, facing the hoop": [
    "Meio campo, de frente para o cesto",
    "中线正对篮筐",
    "Mittellinie zum Korb",
    "От центра к кольцу",
  ],
  "Bottom right corner": [
    "Canto inferior direito",
    "右下角",
    "Unten rechts",
    "Справа внизу",
  ],
  "Right halfway corner": [
    "Meio campo, canto direito",
    "中线右角",
    "Rechte Ecke der Mittellinie",
    "Правый угол у центра",
  ],
  "Place": ["Posicionar", "放置", "Platzieren", "Расстановка"],
  "Draw": ["Desenhar", "绘制", "Zeichnen", "Рисование"],
  "Next slide": [
    "Diapositivo seguinte",
    "下一页",
    "Nächste Folie",
    "Следующий слайд",
  ],
  "Watch": ["Ver", "观看", "Ansehen", "Просмотр"],
  "Move to your phone": [
    "Enviar para o telemóvel",
    "发送到手机",
    "Aufs Handy übertragen",
    "Перенос на телефон",
  ],
  "Send a video": ["Enviar um vídeo", "发送视频", "Video senden", "Отправка видео"],
  "Pick Attack or Defense and tap the court. Drag anyone to move them.": [
    "Escolha Ataque ou Defesa e toque no campo. Arraste os jogadores para os mover.",
    "选择进攻或防守，再点按球场。拖动球员即可移动。",
    "Angriff oder Abwehr wählen und aufs Feld tippen. Spieler zum Verschieben ziehen.",
    "Выберите «Атака» или «Защита» и нажмите на площадку. Игроков можно перетаскивать.",
  ],
  "Pick a line, tap the player, then tap points along the way and choose Finish. Tap a line later to change it.": [
    "Escolha uma linha, toque no jogador e nos pontos do percurso e selecione Terminar. Toque na linha para a editar.",
    "选择线条，点按球员和沿途各点，再选择“结束”。点按线条即可编辑。",
    "Linie wählen, Spieler und Wegpunkte antippen und „Abschließen“ wählen. Zum Ändern die Linie antippen.",
    "Выберите линию, нажмите на игрока и точки пути, затем на «Завершить». Нажмите на линию для правки.",
  ],
  "Add slide starts where everyone ended. Hold a slide to reorder it.": [
    "Adicionar diapositivo mantém as posições finais. Prima sem soltar para reordenar.",
    "新页面沿用球员的结束位置。长按页面可调整顺序。",
    "Neue Folien übernehmen die Endpositionen. Zum Verschieben eine Folie gedrückt halten.",
    "Новый слайд сохраняет конечные позиции игроков. Удерживайте слайд, чтобы изменить порядок.",
  ],
  "Play runs every slide. Everyone moves together and arrives together.": [
    "Ver reproduz todos os diapositivos. Todos iniciam e terminam o movimento ao mesmo tempo.",
    "点按“播放”观看全部页面。所有球员同时出发，同时到达。",
    "„Start“ spielt alle Folien ab. Alle starten zusammen und kommen gleichzeitig an.",
    "«Пуск» показывает все слайды. Игроки начинают и заканчивают движение одновременно.",
  ],
  "Share, then Share play. Send yourself the file and tap it on the phone.": [
    "Escolha Partilhar e Partilhar jogada. Envie o ficheiro para si e abra-o no telemóvel.",
    "依次选择“分享”和“分享战术”。将文件发送给自己，在手机上打开。",
    "„Teilen“ und „Spielzug teilen“ wählen. Die Datei an sich selbst senden und auf dem Handy öffnen.",
    "Выберите «Поделиться», затем «Поделиться комбинацией». Отправьте файл себе и откройте на телефоне.",
  ],
  "Share, then Share animation, makes an MP4 that anyone can watch.": [
    "Escolha Partilhar e Partilhar animação para criar um vídeo MP4.",
    "选择“分享”，再选择“分享动画”以生成 MP4 视频。",
    "„Teilen“ und „Animation teilen“ erstellen ein MP4-Video.",
    "Выберите «Поделиться», затем «Поделиться анимацией» для создания видео MP4.",
  ],
  "Ready for your phone": [
    "Pronto para o telemóvel",
    "可发送到手机",
    "Bereit fürs Handy",
    "Готово для телефона",
  ],
  "Saved as {0}": [
    "Guardado em {0}",
    "已保存至 {0}",
    "Gespeichert unter {0}",
    "Сохранено в {0}",
  ],
  "Send this file to your phone by email, chat or cable. Tap it there and choose Playmaker.": [
    "Envie o ficheiro para o telemóvel por e-mail, mensagem ou cabo. Abra-o com o Playmaker.",
    "通过邮件、聊天或数据线传到手机，点按文件并选择 Playmaker。",
    "Datei per E-Mail, Chat oder Kabel aufs Handy übertragen und mit Playmaker öffnen.",
    "Передайте файл на телефон по почте, в чате или по кабелю и откройте в Playmaker.",
  ],
  "Update this play?": [
    "Atualizar esta jogada?",
    "更新此战术？",
    "Spielzug aktualisieren?",
    "Обновить комбинацию?",
  ],
  "Update your plays?": [
    "Atualizar as jogadas?",
    "更新战术？",
    "Spielzüge aktualisieren?",
    "Обновить комбинации?",
  ],
  "Keep both": [
    "Manter ambos",
    "同时保留",
    "Beide behalten",
    "Сохранить обе версии",
  ],
  "Update": ["Atualizar", "更新", "Aktualisieren", "Обновить"],
  "“{0}” is already on this device. Updating replaces it with the version you just opened.": [
    "«{0}» já existe neste dispositivo. Ao atualizar, será substituída pela versão que acabou de abrir.",
    "此设备已有“{0}”。更新会用刚打开的版本替换它。",
    "„{0}“ ist bereits vorhanden. Beim Aktualisieren wird der Spielzug durch die geöffnete Version ersetzt.",
    "«{0}» уже есть на устройстве. Обновление заменит эту комбинацию открытой версией.",
  ],
  "{0} of these {1} plays are already on this device. Updating replaces them with the versions you just opened.": [
    "Já existem {0} de {1} jogadas neste dispositivo. Ao atualizar, serão substituídas pelas versões abertas.",
    "此设备已有 {1} 个战术中的 {0} 个。更新会用新版本替换它们。",
    "{0} von {1} Spielzügen sind schon vorhanden. Beim Aktualisieren werden sie durch die geöffneten Versionen ersetzt.",
    "На устройстве уже есть {0} из {1} комбинаций. Обновление заменит их открытыми версиями.",
  ],
  "{0} plays added.": [
    "Jogadas adicionadas — {0}",
    "已添加 {0} 个战术",
    "{0} Spielzüge hinzugefügt.",
    "Добавлено комбинаций — {0}",
  ],
  "Caption": ["Legenda", "说明文字", "Einblendung", "Подпись"],
  "Captions": ["Legendas", "说明文字", "Einblendungen", "Подписи"],
  "Hide captions": [
    "Ocultar legendas",
    "隐藏说明文字",
    "Einblendungen ausblenden",
    "Скрыть подписи",
  ],
  "Show captions": [
    "Mostrar legendas",
    "显示说明文字",
    "Einblendungen zeigen",
    "Показать подписи",
  ],
  "A short line that explains the action. It shows while this slide plays and in videos.": [
    "Uma frase curta que explica a ação. Aparece enquanto este diapositivo é reproduzido e nos vídeos.",
    "一句解释动作的简短文字。它会在此页播放时和视频中显示。",
    "Eine kurze Zeile, die die Aktion erklärt. Sie erscheint, während diese Folie abgespielt wird, und in Videos.",
    "Короткая строка, объясняющая действие. Она показывается во время воспроизведения этого слайда и в видео.",
  ],
  "Ball screen": [
    "Bloqueio direto",
    "持球掩护",
    "Ballblock",
    "Заслон для игрока с мячом",
  ],
  "A second line shows in the accent color.": [
    "Uma segunda linha aparece na cor de destaque.",
    "第二行以强调色显示。",
    "Eine zweite Zeile erscheint in der Akzentfarbe.",
    "Вторая строка показывается акцентным цветом.",
  ],
  "Use the slide name": [
    "Usar o nome do diapositivo",
    "使用页面名称",
    "Folienname übernehmen",
    "Взять название слайда",
  ],
  "Use the notes": [
    "Usar as notas",
    "使用备注",
    "Notizen übernehmen",
    "Взять заметки",
  ],
  "Position": ["Posição", "位置", "Position", "Положение"],
  "Automatic": ["Automática", "自动", "Automatisch", "Автоматически"],
  "Top": ["Em cima", "顶部", "Oben", "Сверху"],
  "Bottom": ["Em baixo", "底部", "Unten", "Снизу"],
  "This slide plays for {0} s. Reading the line takes about {1} s.": [
    "Este diapositivo dura {0} s. Ler a frase demora cerca de {1} s.",
    "此页播放 {0} 秒，阅读这行文字约需 {1} 秒。",
    "Diese Folie läuft {0} s. Die Zeile zu lesen dauert etwa {1} s.",
    "Этот слайд идёт {0} с. Чтобы прочитать строку, нужно около {1} с.",
  ],
  "Hold the end for {0} s": [
    "Manter o final durante {0} s",
    "在结尾停留 {0} 秒",
    "Ende {0} s halten",
    "Задержать конец на {0} с",
  ],
  "The end of this slide is held for {0} s.": [
    "O final deste diapositivo fica parado durante {0} s.",
    "此页结尾会停留 {0} 秒。",
    "Das Ende dieser Folie wird {0} s gehalten.",
    "Конец этого слайда задерживается на {0} с.",
  ],
  "Do not hold": ["Não manter", "不停留", "Nicht halten", "Не задерживать"],
  "Remove": ["Remover", "移除", "Entfernen", "Убрать"],
  "With captions": [
    "Com legendas",
    "带说明文字",
    "Mit Einblendungen",
    "С подписями",
  ],
  "The lines you wrote, on the video": [
    "As frases que escreveu, no vídeo",
    "你写的文字会显示在视频上",
    "Ihre Zeilen im Video",
    "Ваши строки на видео",
  ],
  "Without captions": [
    "Sem legendas",
    "不带说明文字",
    "Ohne Einblendungen",
    "Без подписей",
  ],
  "Only the animation": [
    "Só a animação",
    "仅动画",
    "Nur die Animation",
    "Только анимация",
  ],
};
