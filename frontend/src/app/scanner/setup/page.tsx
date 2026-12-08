import type { Metadata } from "next";
import Link from "next/link";
import { ModelCheck } from "@/components/ModelCheck";
import { getScannerConfig, LABEL_TO_SLUG } from "@/config/scanner";
import { getI18n } from "@/lib/lang-server";

export const metadata: Metadata = { title: "Scanner model setup" };

export default async function ScannerSetupPage() {
  const { lang, t } = await getI18n();
  const config = getScannerConfig();
  const labels = Object.keys(LABEL_TO_SLUG);

  return (
    <>
      <Link href="/scanner" className="back-link">
        ← {t.nav.scanner}
      </Link>
      <h1 className="page-title">🛠️ {t.setup.title}</h1>
      <p className="page-lead">{t.setup.lead}</p>

      <ModelCheck lang={lang} modelUrl={config.modelUrl} threshold={config.threshold} labelToSlug={config.labelToSlug} />

      <section className="panel prose">
        <h2>{t.setup.howTitle}</h2>
        {lang === "kk" ? <InstructionsKK labels={labels} /> : <InstructionsRU labels={labels} />}
      </section>

      <section className="panel prose">
        <h2>{lang === "kk" ? "Прототип модель туралы" : "О прототипной модели"}</h2>
        {lang === "kk" ? (
          <p>
            Әдепкі бойынша <code>/models/prototype/</code> қосылған. Бұл модель Teachable Machine экспортының форматында (сол базалық желі
            MobileNetV2 0.35, сол <code>model.json</code> + <code>metadata.json</code> + <code>weights.bin</code> файлдары), бірақ Teachable
            Machine сайтында емес, репозиторийдегі <code>ml/</code> скриптімен Wikimedia Commons-тағы ашық лицензиялы фотолармен оқытылған.
            Оқытуға кірмеген фотолардағы тексеру нәтижелері <code>ml/EVALUATION.md</code> файлында жазылған. Нағыз сабақтағы фотолармен
            Teachable Machine-да оқытылған модель әлі тексерілмеген.
          </p>
        ) : (
          <p>
            По умолчанию подключена <code>/models/prototype/</code>. Эта модель в формате экспорта Teachable Machine (та же базовая сеть
            MobileNetV2 0.35, те же файлы <code>model.json</code> + <code>metadata.json</code> + <code>weights.bin</code>), но обучена не на
            сайте Teachable Machine, а скриптом <code>ml/</code> из репозитория на фотографиях Wikimedia Commons с открытыми лицензиями.
            Результаты проверки на фотографиях, не входивших в обучение, записаны в <code>ml/EVALUATION.md</code>. Модель, обученная в
            Teachable Machine на собственных фотографиях проекта, ещё не проверялась.
          </p>
        )}
      </section>
    </>
  );
}

function LabelList({ labels }: { labels: string[] }) {
  return (
    <ul className="label-chips">
      {labels.map((l) => (
        <li key={l}>
          <code>{l}</code>
        </li>
      ))}
    </ul>
  );
}

function InstructionsKK({ labels }: { labels: string[] }) {
  return (
    <ol>
      <li>
        <a href="https://teachablemachine.withgoogle.com/train/image" target="_blank" rel="noopener noreferrer">
          teachablemachine.withgoogle.com
        </a>{" "}
        сайтын аш → <b>Image Project</b> → <b>Standard image model</b>.
      </li>
      <li>
        Алты класс жаса. Атаулары дәл осындай болуы керек (кіші әріппен, ағылшынша):
        <LabelList labels={labels} />
      </li>
      <li>
        Әр класқа кемінде 50–100 фото жүкте немесе веб-камерамен түсір: әртүрлі жарық, фон, бұрыш, әртүрлі брендтер. Тексеру үшін бірнеше
        фотоны бөлек сақтап қой — оларды оқытуға қоспа.
      </li>
      <li>
        <b>Train Model</b> батырмасын бас. Аяқталған соң <b>Preview</b> терезесінде тексеріп көр.
      </li>
      <li>
        <b>Export Model</b> → <b>Tensorflow.js</b> қойындысы → <b>Download</b> → <b>Download my model</b>. Архивте үш файл болады:{" "}
        <code>model.json</code>, <code>metadata.json</code>, <code>weights.bin</code>.
      </li>
      <li>
        Файлдарды <code>frontend/public/models/foodcheck/</code> қалтасына көшір.
      </li>
      <li>
        <code>.env</code> файлында <code>SCANNER_MODEL_URL=/models/foodcheck/</code> деп жаз. Қажет болса,{" "}
        <code>SCANNER_CONFIDENCE_THRESHOLD</code> (мысалы, <code>0.7</code>) мәнін өзгерт.
      </li>
      <li>
        <code>docker compose up --build</code> арқылы қайта іске қос, содан кейін осы бетті жаңартып, барлық тексерулер ✅ екеніне көз жеткіз.
      </li>
    </ol>
  );
}

function InstructionsRU({ labels }: { labels: string[] }) {
  return (
    <ol>
      <li>
        Открой{" "}
        <a href="https://teachablemachine.withgoogle.com/train/image" target="_blank" rel="noopener noreferrer">
          teachablemachine.withgoogle.com
        </a>{" "}
        → <b>Image Project</b> → <b>Standard image model</b>.
      </li>
      <li>
        Создай шесть классов. Названия должны быть ровно такими (строчными латинскими буквами):
        <LabelList labels={labels} />
      </li>
      <li>
        Для каждого класса загрузи или сними веб-камерой не меньше 50–100 фото: разный свет, фон, ракурс, разные бренды. Отложи несколько фото
        для проверки — не добавляй их в обучение.
      </li>
      <li>
        Нажми <b>Train Model</b>. После обучения проверь модель в окне <b>Preview</b>.
      </li>
      <li>
        <b>Export Model</b> → вкладка <b>Tensorflow.js</b> → <b>Download</b> → <b>Download my model</b>. В архиве три файла:{" "}
        <code>model.json</code>, <code>metadata.json</code>, <code>weights.bin</code>.
      </li>
      <li>
        Скопируй файлы в папку <code>frontend/public/models/foodcheck/</code>.
      </li>
      <li>
        В файле <code>.env</code> укажи <code>SCANNER_MODEL_URL=/models/foodcheck/</code>. При необходимости измени{" "}
        <code>SCANNER_CONFIDENCE_THRESHOLD</code> (например, <code>0.7</code>).
      </li>
      <li>
        Перезапусти <code>docker compose up --build</code>, обнови эту страницу и убедись, что все проверки отмечены ✅.
      </li>
    </ol>
  );
}
