import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.colorScheme) private var scheme
    @State var step: Int = 1

    var body: some View {
        let lang = store.lang
        VStack(spacing: 0) {
            // Progress header
            HStack {
                SammlySpaceLogoMark(size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(ProductInfo.displayName(lang)).font(.headline.weight(.bold))
                    Text(ProductInfo.tagline(lang)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { i in
                        Capsule()
                            .fill(i <= step ? SpaceTheme.primary : Color.secondary.opacity(0.22))
                            .frame(width: i == step ? 24 : 10, height: 6)
                            .animation(SpaceTheme.spring(reduceMotion: store.shouldReduceMotion), value: step)
                    }
                }
            }
            .padding(20)
            Divider()

            // Body
            Group {
                switch step {
                case 1: stepWelcomeLanguage(lang)
                case 2: stepPersona(lang)
                case 3: stepFolders(lang)
                case 4: stepOptionalMonitoring(lang)
                default: stepFirstScan(lang)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(28)

            Divider()
            HStack {
                SammlyBrandFooter(lang: lang, compact: true)
                Spacer()
                if step > 1 {
                    Button(lang == .ar ? "السابق" : "Back") {
                        withAnimation(SpaceTheme.quickEase(reduceMotion: store.shouldReduceMotion)) { step -= 1 }
                    }
                    .buttonStyle(.bordered)
                }
                Button(lang == .ar ? "تصفح ببيانات تجريبية" : "Preview with Demo Data") {
                    store.setDemoMode(true)
                    store.settings.onboardingCompleted = true
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)

                if step < 5 {
                    Button(lang == .ar ? "التالي" : "Continue") {
                        withAnimation(SpaceTheme.quickEase(reduceMotion: store.shouldReduceMotion)) { step += 1 }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SpaceTheme.primary)
                } else {
                    Button(lang == .ar ? "ابدأ الفحص الأول" : "Run First Quick Scan") {
                        store.settings.onboardingCompleted = true
                        store.runScan(fullDepth: false)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(SpaceTheme.primary)
                }
            }
            .padding(18)
        }
        .background(GlassSurfaceBackground(role: .onboarding).ignoresSafeArea())
        .environment(\.layoutDirection, lang.layoutDirection)
        .environment(\.locale, lang.locale)
    }

    private func stepWelcomeLanguage(_ lang: AppLanguage) -> some View {
        VStack(spacing: 22) {
            SammlySpaceLogoMark(size: 86)
            VStack(spacing: 8) {
                Text(lang == .ar ? "مرحبًا بك في صمملي سبيس" : "Welcome to Sammly Space")
                    .font(.largeTitle.weight(.bold))
                Text(lang == .ar ? "أداة محلية خفيفة لفهم مساحة الماك بخصوصية تامة — بدون حذف تلقائي أو اتصال خارجي." : "A lightweight, privacy-first Mac storage explorer — zero auto-delete, zero network requests.")
                    .font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 520)
                SammlyBrandFooter(lang: lang)
                    .padding(.top, 2)
            }
            HStack(spacing: 12) {
                langTile(.system, title: lang == .ar ? "لغة النظام" : "System Default", sub: "Automatic")
                langTile(.ar, title: "العربية", sub: "RTL Layout")
                langTile(.en, title: "English", sub: "LTR Layout")
            }
            .frame(maxWidth: 520)
        }
    }

    private func langTile(_ val: AppLanguage, title: String, sub: String) -> some View {
        let sel = store.settings.language == val
        return Button { store.settings.language = val } label: {
            SpaceCard(padding: 16) {
                VStack(spacing: 4) {
                    Text(title).font(.headline)
                    Text(sub).font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(sel ? SpaceTheme.primary : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    private func stepPersona(_ lang: AppLanguage) -> some View {
        VStack(spacing: 20) {
            Text(lang == .ar ? "كيف تستخدم جهاز Mac؟" : "How do you use your Mac?")
                .font(.title.weight(.bold))
            Text(lang == .ar ? "هذا يخصص الأقسام الظاهرة فقط، ويمكنك تغييره في أي وقت." : "This customizes the visible sections only. Change anytime in Settings.")
                .font(.callout).foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(UserPersona.allCases) { p in
                    let sel = store.settings.persona == p
                    Button {
                        store.settings.persona = p
                        store.settings.developerMode = p.showsDeveloperSections
                    } label: {
                        SpaceCard(padding: 16) {
                            VStack(spacing: 8) {
                                Image(systemName: p.symbol).font(.title2).foregroundStyle(sel ? SpaceTheme.primary : .secondary)
                                Text(p.title(lang)).font(.callout.weight(.semibold)).multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(sel ? SpaceTheme.primary : .clear, lineWidth: 2))
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: 660)
        }
    }

    private func stepFolders(_ lang: AppLanguage) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(lang == .ar ? "اختر المجلدات المسموح بفحصها" : "Choose Folders to Analyze")
                .font(.title.weight(.bold))
            Text(lang == .ar ? "لا نفحص مجلداتك الشخصية أو نطلب صلاحية Full Disk Access تلقائيًا." : "We never scan personal folders or request Full Disk Access automatically.")
                .font(.callout).foregroundStyle(.secondary)
            SpaceCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(lang == .ar ? "المجلدات المختارة:" : "Selected scan folders:").font(.headline)
                        Spacer()
                        Button(lang == .ar ? "إضافة مجلد..." : "Add Folder...") { store.chooseFolderToAdd(asWorkspace: false) }
                            .buttonStyle(.bordered)
                    }
                    if store.settings.scanRoots.isEmpty {
                        Text(lang == .ar ? "لم يتم اختيار مجلدات بعد — سيقتصر الفحص على سعة القرص الكلية حتى تضيف مجلدات." : "No folders added yet — initial scan measures volume capacity only.")
                            .font(.callout).foregroundStyle(.secondary)
                    } else {
                        ForEach(store.settings.scanRoots, id: \.self) { p in
                            HStack {
                                Image(systemName: "folder.fill").foregroundStyle(SpaceTheme.primary)
                                LTRPathText(text: p, font: .callout.monospaced())
                                Button { store.removeScanRoot(p) } label: {
                                    Image(systemName: "minus.circle.fill").foregroundStyle(.secondary)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: 660)
    }

    private func stepOptionalMonitoring(_ lang: AppLanguage) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(lang == .ar ? "المراقبة الاختيارية" : "Optional Monitoring")
                .font(.title.weight(.bold))
            Text(lang == .ar ? "جميع الخيارات معطّلة افتراضيًا لاحترام خصوصيتك وبطاريتك." : "All background options start OFF to respect your privacy and battery.")
                .font(.callout).foregroundStyle(.secondary)
            SpaceCard {
                VStack(alignment: .leading, spacing: 12) {
                    optRow(icon: "menubar.rectangle", title: lang == .ar ? "إظهار في شريط القوائم (Menu Bar)" : "Show in Menu Bar", active: store.settings.menuBarMode != .hidden) {
                        store.settings.menuBarMode = store.settings.menuBarMode == .hidden ? .iconAndFree : .hidden
                    }
                    Divider()
                    optRow(icon: "power.circle", title: lang == .ar ? "التشغيل عند تسجيل الدخول" : "Open at Login", active: store.settings.launchAtLogin) {
                        store.setLaunchAtLogin(!store.settings.launchAtLogin)
                    }
                    Divider()
                    optRow(icon: "bell.badge", title: lang == .ar ? "تنبيهات انخفاض المساحة" : "Low-Space Alerts", active: store.settings.alertsEnabled) {
                        store.setAlertsEnabled(!store.settings.alertsEnabled)
                    }
                    Divider()
                    optRow(icon: "clock", title: lang == .ar ? "مراقبة خفيفة تلقائية" : "Lightweight Auto-Check", active: store.settings.autoLightMonitor) {
                        store.settings.autoLightMonitor.toggle()
                    }
                }
            }
        }
        .frame(maxWidth: 620)
    }

    private func optRow(icon: String, title: String, active: Bool, toggle: @escaping () -> Void) -> some View {
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.title3).foregroundStyle(active ? SpaceTheme.primary : .secondary).frame(width: 26)
                Text(title).font(.callout.weight(.medium))
                Spacer()
                Image(systemName: active ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(active ? SpaceTheme.success : .secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func stepFirstScan(_ lang: AppLanguage) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(SpaceTheme.success)
            Text(lang == .ar ? "جاهز لإنشاء خط الأساس لجهازك" : "Ready for Your First Baseline Scan")
                .font(.title.weight(.bold))
            Text(lang == .ar ? "سنقيس السعة الحقيقية لجهازك الآن دون عرض أي أرقام وهمية." : "We'll measure your real disk capacity right now — no placeholder or fake numbers.")
                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 500)
        }
    }
}
