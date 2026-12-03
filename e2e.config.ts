import type { E2EConfig } from 'e2e';
import { desktop } from '@e2e-dev/desktop';

export default {
  targets: [
    {
      name: 'mac',
      engine: desktop(),
      app: {
        appPath: 'build/Build/Products/Debug/E2EDesktopDemo.app',
      },
    },
  ],
} satisfies E2EConfig;
