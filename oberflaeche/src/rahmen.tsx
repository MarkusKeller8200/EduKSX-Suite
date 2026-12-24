import {
    AppFooter,
    AppHeader,
    cn,
    ColorSchemeToggle,
    ContrastToggle,
    FullscreenButton,
    PageHeader,
    useColorScheme,
    useContrast,
    useViewAlign,
    useViewWidth,
    viewAlignClass,
    ViewAlignToggle,
    viewWidthClass,
    ViewWidthToggle,
} from '@eduksx/ui';
import type { ReactNode } from 'react';
import { adresse, type Suite } from './suite';

const REPO = 'https://github.com/MarkusKeller8200/EduKSX-Suite';

/** Rahmen aller Seiten der Suite: Kopfzeile, Seitenkopf und Fusszeile aus EduKSX-UI (GUIDELINE §4). */
export function Rahmen({ suite, titel, text, children }: { suite?: Suite | null; titel: string; text: string; children: ReactNode }) {
    const [schema, setSchema] = useColorScheme();
    const [kontrast, setKontrast] = useContrast();
    const [ansicht, setAnsicht] = useViewWidth();
    const [ausrichtung] = useViewAlign();
    const stand = suite?.stufe === 'stabil' ? `v${suite.version}` : 'main';
    const breite = viewWidthClass(ansicht);
    const rand = viewAlignClass(ausrichtung, false);

    return (
        <div className="flex min-h-screen flex-col">
            <AppHeader
                homeUrl="/"
                modules={suite?.module.map((m) => ({ key: m.schluessel, name: m.name, url: adresse(m.schluessel) }))}
            >
                <span className="hidden items-center gap-2 desk:flex">
                    <ViewWidthToggle value={ansicht} onChange={setAnsicht} />
                    <ViewAlignToggle />
                    <FullscreenButton />
                </span>
                <ColorSchemeToggle value={schema} onChange={setSchema} />
                <ContrastToggle value={kontrast} onChange={setKontrast} />
            </AppHeader>
            <main id="inhalt" className={cn('flex w-full flex-1 flex-col gap-8 p-4 desk:p-8', breite, rand)}>
                <PageHeader title={titel} description={text} />
                {children}
            </main>
            {suite && (
                <AppFooter
                    version={suite.version}
                    stage={suite.stufe}
                    versionHref={`${REPO}/blob/${stand}/CHANGELOG.md`}
                    helpHref={`${REPO}/blob/${stand}/docs/SELBST-HOSTEN.md`}
                    privacyHref={suite.datenschutz || undefined}
                    legalHref={suite.rechtliches || undefined}
                    sourceUrl={`${REPO}/tree/${stand}`}
                    issuesUrl={`${REPO}/issues/new/choose`}
                    links={[{ label: 'System', href: '/system/' }]}
                    widthClassName={breite}
                    alignClassName={rand}
                />
            )}
        </div>
    );
}
