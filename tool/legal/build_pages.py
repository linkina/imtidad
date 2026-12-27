"""Fabrique les pages légales statiques (web/privacy, web/delete-account).

Lancer depuis la racine du dépôt : python3 tool/legal/build_pages.py
"""

import html
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
CONTACT = "admin@preprodlab.com"
UPDATED = {
    "fr": "Dernière mise à jour : 27 décembre 2026",
    "en": "Last updated: December 27, 2026",
    "ar": "آخر تحديث: 27 ديسمبر 2026",
}
LANG_NAMES = {"fr": "Français", "en": "English", "ar": "العربية"}
FILES = {"fr": "index.html", "en": "en.html", "ar": "ar.html"}

# Chaque section : (titre, [paragraphes ou listes]). Une liste = list de str.
PRIVACY = {
    "fr": {
        "title": "Politique de confidentialité",
        "intro": (
            "Imtidad (امتداد) est une application de lecture du Coran, de wird, "
            "de hifz, d'adhkar et de suivi du jeûne. Cette page explique quelles "
            "données l'application utilise, pourquoi, et comment les supprimer. "
            "Elle s'applique aux applications Android et iPhone et au site web d'Imtidad."
        ),
        "sections": [
            ("En bref", [[
                "Pas de publicité, pas de suivi publicitaire. Statistiques d'utilisation seulement si tu les acceptes.",
                "Aucune donnée n'est vendue ni partagée à des fins commerciales.",
                "Ton wird, ton hifz, ton jeûne et tes statistiques restent sur ton téléphone, sauf la copie de sauvegarde en ligne faite avec un compte Google ou Apple.",
                "Seules les fonctions en ligne (compte, sauvegarde, cercles, signalements, messages) et les statistiques, si tu les acceptes, envoient des données, sur des serveurs Google Firebase.",
                "Tu peux supprimer ton compte à tout moment dans l'application.",
            ]]),
            ("Données qui restent sur ton téléphone", [
                "Sans compte Google ou Apple, ces données ne sont jamais envoyées : progression de lecture et de wird, "
                "marque-pages et versets aimés, hifz et révisions, jours de jeûne, "
                "compteurs d'adhkar, statistiques et défis, réglages, ville choisie, "
                "enregistrements de tasmi3 et récitations téléchargées. Elles sont "
                "effacées si tu désinstalles l'application ou si tu effaces ses données "
                "dans les réglages Android. Avec un compte Google ou Apple, une copie d'une partie "
                "d'entre elles est sauvegardée en ligne (voir « Sauvegarde en ligne » plus bas).",
            ]),
            ("Compte", [
                "Au premier lancement, l'application crée un compte invité anonyme "
                "(Firebase Authentication) : un identifiant technique, sans nom ni e-mail.",
                "Si tu choisis « Continuer avec Google », nous recevons de Google ton nom, "
                "ton adresse e-mail, ta photo de profil et l'identifiant de ton compte Google. "
                "Ils servent uniquement à retrouver ton compte, tes cercles et ta sauvegarde sur un autre "
                "appareil ou sur le web.",
                "Si tu choisis « Continuer avec Apple » (iPhone), nous recevons d'Apple l'identifiant "
                "de ton compte, ton adresse e-mail (ou une adresse masquée, si tu préfères) et ton nom "
                "si tu acceptes de le partager. Ils ont le même usage.",
                "Pour la sécurité et la lutte contre les abus, Firebase traite aussi "
                "l'adresse IP et des informations techniques (système, version de "
                "l'application) lors de la connexion.",
            ]),
            ("Données enregistrées en ligne (Cloud Firestore)", [[
                "Cercles (khatma ensemble) : nom du cercle, code d'invitation, nom que tu "
                "affiches, réglages du cercle, jours lus, sourates de hifz validées, "
                "résultats du quiz (note et classement), et les questions que la créatrice "
                "écrit pour son cercle. Ces informations sont visibles seulement par les "
                "membres du cercle.",
                "Banque de questions (administratrice et testeurs désignés seulement) : "
                "question, réponses, source, thème, prénom de l'auteur ou de l'autrice. Une "
                "question validée est jouée dans les cercles, sans le nom de son auteur.",
                "Signalements : le contenu signalé (par exemple un verset), la raison, ton "
                "commentaire et l'identifiant de ton compte. Seule l'administratrice les lit.",
                "Messages « Nous contacter » : sujet, message, adresse e-mail si tu la donnes, "
                "nom et e-mail de ton compte Google ou Apple si tu coches « Joindre mon nom et mon e-mail », "
                "langue et version de l'application, et la réponse de l'administratrice. "
                "Seuls toi et l'administratrice les lisez.",
                "Sauvegarde en ligne (compte Google ou Apple uniquement) : progression de lecture et de "
                "wird, plan de khatma, hifz et révisions, compteurs d'adhkar et de tasbih (y "
                "compris les dhikr que tu ajoutes), jours de jeûne, marque-pages et versets "
                "aimés. Elle est envoyée automatiquement une fois par jour quand l'application "
                "est ouverte, ou quand tu touches « Sauvegarder maintenant ». Seul ton compte "
                "peut la lire. Les réglages, la ville, les enregistrements de tasmi3 et les "
                "récitations téléchargées n'y sont pas.",
                "Testeurs uniquement : prénom choisi et versets vérifiés pendant la relecture.",
            ]]),
            ("Statistiques d'utilisation (avec ton accord)", [
                "Sur Android, l'application te demande une fois si tu acceptes les statistiques "
                "d'utilisation. Sans ton accord, rien n'est envoyé et l'application marche "
                "exactement pareil.",
                "Si tu acceptes, Google Analytics (Google) reçoit le nom des sections ouvertes "
                "(par exemple « Hifz » ou « Adhkar ») et le temps passé, avec un identifiant "
                "technique propre à l'application et des informations générales : modèle du "
                "téléphone, version, langue, pays ou région approximatifs. Comme l'application est religieuse, "
                "ces informations peuvent révéler une conviction : c'est pourquoi nous demandons ton accord.",
                "Nous n'envoyons jamais à Google Analytics ton nom, ton e-mail, les sourates ou "
                "versets lus, tes jours de jeûne, tes erreurs de tasmi3 ni ta ville choisie. Ces statistiques servent "
                "seulement à améliorer l'application, jamais à la publicité.",
                "Tu peux retirer ton accord à tout moment dans Réglages → « Statistiques "
                "d'utilisation » : l'envoi s'arrête et l'identifiant est effacé du téléphone. Les "
                "données liées à cet identifiant sont gardées au plus 14 mois par Google Analytics.",
            ]),
            ("Autorisations du téléphone", [[
                "Localisation : sert à calculer les heures de prière et la direction de la "
                "qibla, directement sur le téléphone. Ta position n'est jamais envoyée. "
                "Tu peux aussi choisir une ville à la main.",
                "Micro : sert au tasmi3. L'enregistrement reste sur ton téléphone. Le mode "
                "« reconnaissance vocale » utilise le service de reconnaissance vocale de ton "
                "téléphone (par exemple Google, ou Apple sur iPhone), selon les règles de ce service.",
                "Notifications, alarmes exactes et démarrage : servent aux rappels (prières, "
                "wird, défis) que tu actives.",
            ]]),
            ("Services tiers", [[
                "Google Firebase (Authentication, Cloud Firestore, Hosting), fourni par Google : "
                "https://policies.google.com/privacy",
                "Connexion Google (Google Sign-In), si tu la choisis.",
                "Connexion avec Apple, si tu la choisis : https://www.apple.com/legal/privacy/",
                "Récitations audio : les fichiers sont téléchargés depuis les serveurs de Quran "
                "Foundation (quran.foundation) et de MP3Quran.net (mp3quran.net, sourates et "
                "minutages des versets) pour Hafs et Warsh, et d'EveryAyah (everyayah.com) et "
                "d'Internet Archive (archive.org) pour "
                "Warsh ; comme pour toute page web, ces serveurs voient ton adresse IP. Aucune "
                "autre donnée ne leur est envoyée.",
            ]]),
            ("Sécurité", [
                "Les échanges avec les serveurs sont chiffrés (HTTPS). L'accès aux données en "
                "ligne est limité par des règles : chacun ne lit que ses cercles et sa propre sauvegarde, et seule "
                "l'administratrice lit les signalements et les messages.",
            ]),
            ("Conservation et suppression", [
                "Les données du compte et des cercles sont gardées tant que le compte existe. "
                "Dans l'application, Menu → Compte → « Supprimer mon compte » supprime le "
                "compte, te retire de tes cercles, efface tes résultats de quiz, tes questions "
                "en brouillon et ta sauvegarde en ligne. Tu peux aussi "
                f"demander la suppression par e-mail à {CONTACT} ; elle est faite sous 30 jours.",
                "Les signalements et messages sont gardés le temps de les traiter, au plus "
                "12 mois, puis supprimés, ou plus tôt sur demande.",
            ]),
            ("Tes droits", [
                "Tu peux demander l'accès à tes données, leur correction ou leur suppression, "
                f"en écrivant à {CONTACT}. Nous répondons sous 30 jours.",
            ]),
            ("Enfants", [
                "L'application ne s'adresse pas aux enfants de moins de 13 ans et ne leur "
                "demande sciemment aucune donnée personnelle.",
            ]),
            ("Modifications", [
                "Cette politique peut être mise à jour. La date en haut de la page indique la "
                "dernière version.",
            ]),
            ("Contact", [f"{CONTACT}"]),
        ],
    },
    "en": {
        "title": "Privacy policy",
        "intro": (
            "Imtidad (امتداد) is an app for reading the Quran, keeping a daily wird, "
            "memorising (hifz), adhkar and tracking fasts. This page explains which data "
            "the app uses, why, and how to delete it. It applies to the Android and iPhone apps and "
            "to the Imtidad website."
        ),
        "sections": [
            ("In short", [[
                "No ads, no ad tracking. Usage statistics only if you accept them.",
                "No data is sold or shared for commercial purposes.",
                "Your wird, hifz, fasts and statistics stay on your phone, except the online backup copy made with a Google or Apple account.",
                "Only online features (account, backup, circles, reports, messages) and usage statistics, if you accept them, send data, to Google Firebase servers.",
                "You can delete your account at any time in the app.",
            ]]),
            ("Data that stays on your phone", [
                "Without a Google or Apple account, this data is never sent: reading and wird progress, bookmarks and liked "
                "verses, hifz and reviews, fasting days, adhkar counters, statistics and "
                "challenges, settings, chosen city, tasmi3 recordings and downloaded "
                "recitations. It is erased if you uninstall the app or clear its data in "
                "Android settings. With a Google or Apple account, a copy of part of it is backed up "
                "online (see \"Online backup\" below).",
            ]),
            ("Account", [
                "On first launch, the app creates an anonymous guest account (Firebase "
                "Authentication): a technical identifier, with no name or e-mail.",
                "If you choose \"Continue with Google\", we receive from Google your name, "
                "e-mail address, profile photo and Google account identifier. They are only "
                "used to find your account, circles and backup on another device or on the web.",
                "If you choose \"Continue with Apple\" (iPhone), we receive from Apple your account "
                "identifier, your e-mail address (or a hidden address, if you prefer) and your name if "
                "you agree to share it. They are used for the same purpose.",
                "For security and abuse prevention, Firebase also processes your IP address "
                "and technical information (system, app version) when you sign in.",
            ]),
            ("Data stored online (Cloud Firestore)", [[
                "Circles (khatma together): circle name, invitation code, the name you display, "
                "circle settings, days read, hifz surahs validated, quiz results (score and "
                "ranking), and the questions the creator writes for the circle. This is "
                "visible only to circle members.",
                "Question bank (administrator and designated testers only): question, answers, "
                "source, theme, the author's first name. A validated question is played in "
                "circles, without its author's name.",
                "Reports: the reported content (for example a verse), the reason, your comment "
                "and your account identifier. Only the administrator reads them.",
                "\"Contact us\" messages: topic, message, your e-mail if you give it, your "
                "Google or Apple account name and e-mail if you tick \"Include my name and email\", app language "
                "and version, and the administrator's reply. Only you and the administrator "
                "read them.",
                "Online backup (Google or Apple account only): reading and wird progress, khatma plan, "
                "hifz and reviews, adhkar and tasbih counters (including the dhikr you add), "
                "fasting days, bookmarks and liked verses. It is sent automatically once a day "
                "when the app is open, or when you tap \"Back up now\". Only your account can "
                "read it. Settings, city, tasmi3 recordings and downloaded recitations are not "
                "included.",
                "Testers only: chosen first name and verses checked during proofreading.",
            ]]),
            ("Usage statistics (with your consent)", [
                "On Android, the app asks you once whether you accept usage statistics. Without "
                "your consent, nothing is sent and the app works exactly the same.",
                "If you accept, Google Analytics (Google) receives the names of the sections you "
                "open (for example \"Hifz\" or \"Adhkar\") and the time spent, with a technical "
                "identifier specific to the app and general information: phone model, version, "
                "language, approximate country or region. As the app is religious, this information may reveal a "
                "belief: this is why we ask for your consent.",
                "We never send Google Analytics your name, e-mail, the surahs or verses you read, "
                "your fasting days, your tasmi3 mistakes or your chosen city. These statistics are only used to "
                "improve the app, never for advertising.",
                "You can withdraw your consent at any time in Settings → \"Usage statistics\": "
                "sending stops and the identifier is erased from the phone. Data linked to this "
                "identifier is kept for at most 14 months by Google Analytics.",
            ]),
            ("Phone permissions", [[
                "Location: used to compute prayer times and the qibla direction, on the phone "
                "itself. Your location is never sent. You can also pick a city manually.",
                "Microphone: used for tasmi3. The recording stays on your phone. The \"speech "
                "recognition\" mode uses your phone's speech recognition service (for example "
                "Google, or Apple on iPhone), under that service's terms.",
                "Notifications, exact alarms and start-up: used for the reminders (prayers, "
                "wird, challenges) you turn on.",
            ]]),
            ("Third-party services", [[
                "Google Firebase (Authentication, Cloud Firestore, Hosting), provided by Google: "
                "https://policies.google.com/privacy",
                "Google Sign-In, if you choose it.",
                "Sign in with Apple, if you choose it: https://www.apple.com/legal/privacy/",
                "Audio recitations: files are downloaded from Quran Foundation servers "
                "(quran.foundation) and MP3Quran.net (mp3quran.net, surahs and verse timings) "
                "for Hafs and Warsh, and from EveryAyah (everyayah.com) and Internet Archive "
                "(archive.org) for Warsh; as "
                "with any web page, these servers see your IP address. No other data is sent "
                "to them.",
            ]]),
            ("Security", [
                "Exchanges with the servers are encrypted (HTTPS). Access to online data is "
                "restricted by rules: everyone reads only their own circles and their own backup, and only the "
                "administrator reads reports and messages.",
            ]),
            ("Retention and deletion", [
                "Account and circle data are kept as long as the account exists. In the app, "
                "Menu → Account → \"Delete my account\" deletes the account, removes you from "
                "your circles, erases your quiz results, your draft questions and your online "
                "backup. You can also request "
                f"deletion by e-mail at {CONTACT}; it is done within 30 days.",
                "Reports and messages are kept while they are handled, at most 12 months, "
                "then deleted, or earlier on request.",
            ]),
            ("Your rights", [
                "You can ask to access, correct or delete your data by writing to "
                f"{CONTACT}. We reply within 30 days.",
            ]),
            ("Children", [
                "The app is not directed at children under 13 and does not knowingly collect "
                "personal data from them.",
            ]),
            ("Changes", [
                "This policy may be updated. The date at the top of the page shows the latest "
                "version.",
            ]),
            ("Contact", [f"{CONTACT}"]),
        ],
    },
    "ar": {
        "title": "سياسة الخصوصية",
        "intro": (
            "امتداد (Imtidad) تطبيق لقراءة القرآن والورد اليومي والحفظ والأذكار ومتابعة "
            "الصيام. توضّح هذه الصفحة البيانات التي يستعملها التطبيق، ولماذا، وكيف تحذفها. "
            "وتنطبق على تطبيقي أندرويد وآيفون وعلى موقع امتداد."
        ),
        "sections": [
            ("باختصار", [[
                "لا إعلانات، ولا تتبّع إعلاني. وإحصاءات الاستخدام لا تُرسل إلا بموافقتك.",
                "لا تُباع أي بيانات ولا تُشارك لأغراض تجارية.",
                "وردك وحفظك وصيامك وإحصاءاتك تبقى على هاتفك، إلا النسخة الاحتياطية التي تُحفظ على الإنترنت مع حساب Google أو Apple.",
                "الميزات المتصلة بالإنترنت فقط (الحساب، النسخ الاحتياطي، الحلقات، البلاغات، الرسائل) وإحصاءات الاستخدام، إذا وافقت عليها، ترسل بيانات إلى خوادم Google Firebase.",
                "يمكنك حذف حسابك في أي وقت من داخل التطبيق.",
            ]]),
            ("بيانات تبقى على هاتفك", [
                "بدون حساب Google أو Apple لا تُرسل هذه البيانات أبدًا: تقدّم القراءة والورد، والعلامات والآيات المفضلة، "
                "والحفظ والمراجعة، وأيام الصيام، وعدّادات الأذكار، والإحصاءات والتحديات، "
                "والإعدادات، والمدينة المختارة، وتسجيلات التسميع، والتلاوات المحمّلة. "
                "وتُحذف إذا أزلت التطبيق أو مسحت بياناته من إعدادات أندرويد. ومع حساب Google أو Apple "
                "تُحفظ نسخة من جزء منها على الإنترنت (انظر «النسخ الاحتياطي» أدناه).",
            ]),
            ("الحساب", [
                "عند أول تشغيل، ينشئ التطبيق حساب ضيف مجهول الهوية (Firebase Authentication): "
                "معرّف تقني بلا اسم ولا بريد إلكتروني.",
                "إذا اخترت «المتابعة بحساب Google»، نتلقّى من Google اسمك وبريدك الإلكتروني "
                "وصورة ملفك ومعرّف حسابك. ولا تُستعمل إلا لاسترجاع حسابك وحلقاتك ونسختك الاحتياطية على جهاز آخر "
                "أو على الموقع.",
                "إذا اخترت المتابعة بحساب Apple (على آيفون)، نتلقّى من Apple معرّف حسابك وبريدك "
                "الإلكتروني (أو عنوانًا مخفيًا إن فضّلت ذلك) واسمك إن وافقت على مشاركته. وتُستعمل "
                "للغرض نفسه.",
                "لأغراض الأمان ومنع إساءة الاستخدام، تعالج Firebase أيضًا عنوان IP ومعلومات "
                "تقنية (النظام، إصدار التطبيق) عند تسجيل الدخول.",
            ]),
            ("بيانات محفوظة على الإنترنت (Cloud Firestore)", [[
                "الحلقات (الختمة معًا): اسم الحلقة، ورمز الدعوة، والاسم الذي تعرضه، وإعدادات "
                "الحلقة، والأيام المقروءة، والسور المحفوظة المعتمدة، ونتائج المسابقة (الدرجة "
                "والترتيب)، والأسئلة التي تكتبها منشئة الحلقة. لا يراها إلا أعضاء الحلقة.",
                "بنك الأسئلة (للمشرفة والمختبِرين المعيّنين فقط): السؤال، والأجوبة، والمصدر، "
                "والموضوع، واسم كاتب السؤال. يُستعمل السؤال المعتمد في الحلقات دون اسم كاتبه.",
                "البلاغات: المحتوى المُبلّغ عنه (آية مثلًا)، والسبب، وتعليقك، ومعرّف حسابك. "
                "لا تطّلع عليها إلا المشرفة.",
                "رسائل «تواصل معنا»: الموضوع، والرسالة، وبريدك إن ذكرته، واسم حسابك في Google أو Apple وبريده "
                "إن اخترت «إرفاق اسمي وبريدي الإلكتروني»، ولغة التطبيق وإصداره، وردّ المشرفة. "
                "لا يطّلع عليها إلا أنت والمشرفة.",
                "النسخ الاحتياطي (مع حساب Google أو Apple فقط): تقدّم القراءة والورد، وخطة الختمة، "
                "والحفظ والمراجعة، وعدّادات الأذكار والتسبيح (ومنها الأذكار التي تضيفها)، "
                "وأيام الصيام، والعلامات والآيات المفضلة. تُرسل تلقائيًا مرة في اليوم عند فتح "
                "التطبيق، أو حين تضغط «احفظ الآن». لا يقرؤها إلا حسابك. ولا تشمل الإعدادات "
                "والمدينة وتسجيلات التسميع والتلاوات المحمّلة.",
                "للمختبِرين فقط: الاسم المختار والآيات التي تمت مراجعتها.",
            ]]),
            ("إحصاءات الاستخدام (بموافقتك)", [
                "على أندرويد، يسألك التطبيق مرة واحدة إن كنت توافق على إحصاءات الاستخدام. بدون "
                "موافقتك لا يُرسل شيء، ويعمل التطبيق بالطريقة نفسها تمامًا.",
                "إذا وافقت، تتلقّى Google Analytics (من Google) أسماء الأقسام التي تفتحها (مثل "
                "«الحفظ» أو «الأذكار») والوقت المقضي فيها، مع معرّف تقني خاص بالتطبيق ومعلومات عامة: "
                "طراز الهاتف، والإصدار، واللغة، والبلد أو المنطقة تقريبًا. ولأن التطبيق ديني، قد تكشف "
                "هذه المعلومات عن معتقد، ولهذا نطلب موافقتك.",
                "لا نرسل أبدًا إلى Google Analytics اسمك ولا بريدك ولا السور أو الآيات التي تقرؤها "
                "ولا أيام صيامك ولا أخطاءك في التسميع ولا مدينتك المختارة. وتُستعمل هذه الإحصاءات لتحسين "
                "التطبيق فقط، لا للإعلانات أبدًا.",
                "يمكنك سحب موافقتك في أي وقت من الإعدادات ← «إحصاءات الاستخدام»: يتوقف الإرسال "
                "ويُمحى المعرّف من الهاتف. وتحتفظ Google Analytics بالبيانات المرتبطة بهذا المعرّف "
                "14 شهرًا على الأكثر.",
            ]),
            ("أذونات الهاتف", [[
                "الموقع: لحساب مواقيت الصلاة واتجاه القبلة على الهاتف نفسه. لا يُرسل موقعك أبدًا. "
                "ويمكنك أيضًا اختيار مدينة يدويًا.",
                "الميكروفون: للتسميع. يبقى التسجيل على هاتفك. ويستعمل وضع «التعرّف على الكلام» "
                "خدمة التعرّف على الكلام في هاتفك (مثل Google، أو Apple على آيفون) وفق شروط تلك الخدمة.",
                "الإشعارات والمنبّهات الدقيقة والتشغيل عند الإقلاع: للتذكيرات التي تفعّلها "
                "(الصلاة، الورد، التحديات).",
            ]]),
            ("خدمات خارجية", [[
                "Google Firebase (Authentication وCloud Firestore وHosting) من Google: "
                "https://policies.google.com/privacy",
                "تسجيل الدخول بحساب Google، إن اخترته.",
                "تسجيل الدخول بحساب Apple، إن اخترته: https://www.apple.com/legal/privacy/",
                "التلاوات الصوتية: تُحمّل الملفات من خوادم Quran Foundation (quran.foundation) "
                "ومن MP3Quran.net (mp3quran.net، السور وتوقيت الآيات) لروايتي حفص وورش، "
                "ومن EveryAyah (everyayah.com) وInternet Archive (archive.org) لرواية ورش، "
                "وترى هذه الخوادم عنوان "
                "IP كأي صفحة ويب. ولا تُرسل إليها أي بيانات أخرى.",
            ]]),
            ("الأمان", [
                "الاتصال بالخوادم مشفّر (HTTPS). والوصول إلى البيانات على الإنترنت محدود بقواعد: "
                "لا يقرأ كلٌّ إلا حلقاته ونسخته الاحتياطية، ولا تقرأ البلاغات والرسائل إلا المشرفة.",
            ]),
            ("مدة الحفظ والحذف", [
                "تُحفظ بيانات الحساب والحلقات ما دام الحساب قائمًا. في التطبيق: القائمة ← الحساب "
                "← «حذف حسابي» يحذف الحساب ويخرجك من حلقاتك ويمحو نتائجك في المسابقة وأسئلتك "
                "غير المعتمدة ونسختك الاحتياطية. ويمكنك أيضًا "
                f"طلب الحذف بالبريد الإلكتروني على {CONTACT}، ويتم خلال 30 يومًا.",
                "تُحفظ البلاغات والرسائل مدة معالجتها، 12 شهرًا على الأكثر، ثم تُحذف، أو قبل ذلك "
                "عند الطلب.",
            ]),
            ("حقوقك", [
                "يمكنك طلب الاطلاع على بياناتك أو تصحيحها أو حذفها بمراسلتنا على "
                f"{CONTACT}. نردّ خلال 30 يومًا.",
            ]),
            ("الأطفال", [
                "التطبيق غير موجّه للأطفال دون 13 سنة، ولا يجمع منهم عن علم أي بيانات شخصية.",
            ]),
            ("التعديلات", [
                "قد تُحدَّث هذه السياسة. ويدلّ التاريخ أعلى الصفحة على آخر نسخة.",
            ]),
            ("التواصل", [f"{CONTACT}"]),
        ],
    },
}

DELETE = {
    "fr": {
        "title": "Supprimer ton compte Imtidad",
        "intro": (
            "Imtidad existe pour Android, pour iPhone et sur le web. Tu peux supprimer ton compte et tes "
            "données en ligne de deux façons."
        ),
        "sections": [
            ("1. Dans l'application", [[
                "Ouvre le menu ☰, puis « Compte ».",
                "Touche « Supprimer mon compte », puis confirme.",
                "Si ton compte est relié à Google ou à Apple, connecte-toi à nouveau pour confirmer.",
            ]]),
            ("2. Par e-mail", [
                f"Écris à {CONTACT} depuis l'adresse de ton compte Google ou Apple (ou indique le nom "
                "affiché dans tes cercles) avec l'objet « Supprimer mon compte ». La "
                "suppression est faite sous 30 jours et nous te le confirmons.",
            ]),
            ("Ce qui est supprimé", [[
                "Ton compte (identifiant, et nom, e-mail et photo du compte Google ou Apple s'il est relié).",
                "Ta présence dans les cercles : tu en sors, tes jours lus et tes résultats de quiz sont effacés, et un cercle que tu as créé passe au membre suivant (ou est supprimé si tu es seul ou seule).",
                "Tes questions en brouillon dans la banque de questions (testeurs).",
                "Ta sauvegarde en ligne, si tu en as une.",
                "Ta fiche de testeur, si tu en as une.",
                "Sur demande par e-mail : tes signalements et tes messages.",
            ]]),
            ("Ce qui est gardé", [
                "Les questions que tu as écrites pour un cercle restent dans ce cercle, sans "
                "ton nom ; les questions validées de la banque restent dans la banque d'Imtidad "
                "(ton prénom en est retiré sur demande). "
                "Les signalements et messages sont gardés au plus 12 mois s'ils ne sont pas "
                "supprimés sur demande. Les données enregistrées sur ton téléphone (wird, hifz, "
                "jeûne…) restent sur le téléphone : désinstalle l'application (ou efface ses "
                "données dans les réglages Android) pour les effacer.",
            ]),
        ],
        "privacy_link": "Politique de confidentialité",
    },
    "en": {
        "title": "Delete your Imtidad account",
        "intro": (
            "Imtidad is available for Android, iPhone and the web. You can delete your account and your "
            "online data in two ways."
        ),
        "sections": [
            ("1. In the app", [[
                "Open the ☰ menu, then \"Account\".",
                "Tap \"Delete my account\", then confirm.",
                "If your account is linked to Google or Apple, sign in again to confirm.",
            ]]),
            ("2. By e-mail", [
                f"Write to {CONTACT} from your Google or Apple account address (or give the name you "
                "display in your circles) with the subject \"Delete my account\". Deletion is "
                "done within 30 days and we confirm it to you.",
            ]),
            ("What is deleted", [[
                "Your account (identifier, and the name, e-mail and photo of your Google or Apple account if linked).",
                "Your presence in circles: you leave them, your days read and quiz results are erased, and a circle you created is handed to the next member (or deleted if you are alone).",
                "Your draft questions in the question bank (testers).",
                "Your online backup, if you have one.",
                "Your tester record, if you have one.",
                "On request by e-mail: your reports and messages.",
            ]]),
            ("What is kept", [
                "Questions you wrote for a circle stay in that circle, without your name; "
                "validated questions in the bank stay in Imtidad's bank (your first name is "
                "removed on request). "
                "Reports and messages are kept at most 12 months unless deleted on request. "
                "Data saved on your phone (wird, hifz, fasts…) stays there: uninstall the app "
                "(or clear its data in Android settings) to erase it.",
            ]),
        ],
        "privacy_link": "Privacy policy",
    },
    "ar": {
        "title": "حذف حسابك في امتداد",
        "intro": (
            "تطبيق امتداد متوفر على أندرويد وآيفون والويب. يمكنك حذف حسابك وبياناتك على الإنترنت "
            "بطريقتين."
        ),
        "sections": [
            ("1. من داخل التطبيق", [[
                "افتح القائمة ☰ ثم «الحساب».",
                "اضغط «حذف حسابي» ثم أكّد.",
                "إذا كان حسابك مرتبطًا بـ Google أو Apple، سجّل الدخول من جديد للتأكيد.",
            ]]),
            ("2. بالبريد الإلكتروني", [
                f"راسلنا على {CONTACT} من عنوان حسابك في Google أو Apple (أو اذكر الاسم الذي تعرضه في "
                "حلقاتك) بعنوان «حذف حسابي». يتم الحذف خلال 30 يومًا ونؤكّده لك.",
            ]),
            ("ما الذي يُحذف", [[
                "حسابك (المعرّف، واسم حساب Google أو Apple وبريده وصورته إن كان مرتبطًا).",
                "وجودك في الحلقات: تخرج منها، وتُمحى أيامك المقروءة ونتائجك في المسابقة، وتنتقل الحلقة التي أنشأتها إلى العضو التالي (أو تُحذف إن كنت وحدك).",
                "أسئلتك غير المعتمدة في بنك الأسئلة (للمختبِرين).",
                "نسختك الاحتياطية على الإنترنت إن وُجدت.",
                "بطاقة المختبِر إن وُجدت.",
                "عند الطلب بالبريد: بلاغاتك ورسائلك.",
            ]]),
            ("ما الذي يبقى", [
                "الأسئلة التي كتبتها لحلقة تبقى فيها دون اسمك، والأسئلة المعتمدة في البنك تبقى "
                "في بنك امتداد (ويُزال اسمك منها عند الطلب). وتُحفظ البلاغات والرسائل "
                "12 شهرًا على الأكثر ما لم تُحذف بطلب. أما البيانات المحفوظة على هاتفك (الورد، "
                "الحفظ، الصيام…) فتبقى عليه: أزل التطبيق أو امسح بياناته من إعدادات أندرويد "
                "لحذفها.",
            ]),
        ],
        "privacy_link": "سياسة الخصوصية",
    },
}

CSS = """
:root { color-scheme: light dark; --gold: #9A7712; --green: #1F6B4F; }
* { box-sizing: border-box; }
body { margin: 0; font: 16px/1.65 system-ui, -apple-system, "Segoe UI", Roboto,
  "Noto Sans Arabic", Tahoma, sans-serif; background: #FBF8F1; color: #1d1d1b; }
@media (prefers-color-scheme: dark) { body { background: #12161A; color: #ECE8DF; } }
header { background: var(--green); color: #fff; padding: 20px 16px; }
header .wrap { display: flex; align-items: center; gap: 14px; }
header img { width: 48px; height: 48px; border-radius: 12px; }
header .brand { font-size: 1.25rem; font-weight: 700; }
.wrap { max-width: 760px; margin: 0 auto; }
main { padding: 8px 16px 48px; }
h1 { font-size: 1.6rem; margin: 24px 0 4px; }
h2 { font-size: 1.15rem; margin: 28px 0 8px; color: var(--gold); }
.updated { opacity: .7; font-size: .9rem; margin: 0 0 16px; }
.langs { margin-top: 8px; font-size: .9rem; }
.langs a { color: #fff; margin-inline-end: 12px; }
.langs a[aria-current] { font-weight: 700; text-decoration: none; }
a { color: var(--green); }
@media (prefers-color-scheme: dark) { a { color: #6FC9A0; } }
ul, ol { padding-inline-start: 22px; }
li { margin: 4px 0; }
footer { opacity: .7; font-size: .85rem; padding: 24px 16px; text-align: center; }
"""


def linkify(text: str) -> str:
    out = html.escape(text)
    out = out.replace(CONTACT, f'<a href="mailto:{CONTACT}">{CONTACT}</a>')
    for url in (
        "https://policies.google.com/privacy",
        "https://www.apple.com/legal/privacy/",
    ):
        out = out.replace(url, f'<a href="{url}">{url}</a>')
    return out


def render(kind: str, lang: str, data: dict) -> str:
    rtl = lang == "ar"
    folder = "privacy" if kind == "privacy" else "delete-account"
    langs = " ".join(
        f'<a href="/{folder}/{FILES[l] if l != "fr" else ""}" lang="{l}"'
        + (' aria-current="page"' if l == lang else "")
        + f">{LANG_NAMES[l]}</a>"
        for l in ("ar", "fr", "en")
    )
    body = []
    for title, blocks in data["sections"]:
        body.append(f"<h2>{html.escape(title)}</h2>")
        for b in blocks:
            if isinstance(b, list):
                tag = "ol" if kind == "delete" and title[:2] in ("1.",) else "ul"
                items = "".join(f"<li>{linkify(i)}</li>" for i in b)
                body.append(f"<{tag}>{items}</{tag}>")
            else:
                body.append(f"<p>{linkify(b)}</p>")
    if kind == "delete":
        href = f"/privacy/{FILES[lang] if lang != 'fr' else ''}"
        body.append(f'<p><a href="{href}">{html.escape(data["privacy_link"])}</a></p>')
    name = "امتداد" if rtl else "Imtidad"
    return f"""<!DOCTYPE html>
<html lang="{lang}" dir="{'rtl' if rtl else 'ltr'}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(data['title'])} · Imtidad</title>
<link rel="icon" href="/favicon.png">
<style>{CSS}</style>
</head>
<body>
<header><div class="wrap">
<img src="/icons/Icon-192.png" alt="">
<div><div class="brand">{name}</div>
<nav class="langs">{langs}</nav></div>
</div></header>
<main class="wrap">
<h1>{html.escape(data['title'])}</h1>
<p class="updated">{UPDATED[lang]}</p>
<p>{linkify(data['intro'])}</p>
{''.join(body)}
</main>
<footer>Imtidad · <a href="mailto:{CONTACT}">{CONTACT}</a></footer>
</body>
</html>
"""


def main() -> None:
    for kind, folder, content in (
        ("privacy", "privacy", PRIVACY),
        ("delete", "delete-account", DELETE),
    ):
        out = ROOT / "web" / folder
        out.mkdir(parents=True, exist_ok=True)
        for lang, data in content.items():
            (out / FILES[lang]).write_text(render(kind, lang, data), encoding="utf-8")
            print("écrit", out / FILES[lang])


if __name__ == "__main__":
    main()
