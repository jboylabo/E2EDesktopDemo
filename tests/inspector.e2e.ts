import { beforeEach, describe, test } from '@e2e-dev/desktop';
import { expect } from 'e2e';

describe('Webhook & Event Inspector', () => {
  beforeEach(async ({ app }) => {
    await app.open();
  });

  test('simulates a new event and selects it in the detail pane', async ({ screen }) => {
    await screen.getByRole('button', 'Simulate Event').tap();

    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 4 of 4 events');
    await expect(screen.getByTestId(/^event-row-/)).toHaveCount(4);
    await expect(screen.getByTestId('event-row-evt-1004')).toContainText('200 OK');
    await expect(screen.getByTestId('detail-event-id')).toHaveText('evt-1004');
    await expect(screen.getByTestId('detail-event-type')).toHaveText('order.fulfilled');
    await expect(screen.getByTestId('detail-event-status')).toHaveText('200 OK');
    await expect(screen.getByTestId('detail-event-payload')).toContainText('"simulatedIndex": 1');
    await expect(screen.getByTestId('last-action-status')).toHaveText('Simulated evt-1004 (200 OK)');
  });

  test('retries a failed event and marks delivery as 200 OK', async ({ screen }) => {
    await screen.getByTestId('event-row-evt-1002').tap();
    await screen.getByTestId('detail-event-id').filter({ hasText: /^evt-1002$/ }).waitFor();
    await screen.getByRole('button', 'Retry Delivery').tap();

    await expect(screen.getByTestId('detail-event-id')).toHaveText('evt-1002');
    await expect(screen.getByTestId('detail-event-status')).toHaveText('200 OK');
    await expect(screen.getByTestId('detail-event-attempts')).toHaveText('Attempts: 2');
    await expect(screen.getByTestId('detail-event-payload')).toContainText(
      '"resolution": "delivered_on_retry"',
    );
    await expect(screen.getByTestId('event-row-evt-1003')).toContainText('500 Error');
  });

  test('clears all events from the list', async ({ screen }) => {
    await screen.getByRole('button', 'Clear').tap();

    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 0 of 0 events');
    await expect(screen.getByTestId(/^event-row-/)).toHaveCount(0);
    await expect(screen.getByTestId('empty-events-placeholder')).toHaveText('No matching events');
    await expect(screen.getByTestId('detail-empty-placeholder')).toHaveText('No event selected');
  });

  test('filters events by sidebar channel selection', async ({ screen }) => {
    await screen.getByRole('button', 'orders.events').tap();

    await expect(screen.getByTestId('active-filter-status')).toHaveText(
      'Channel: orders.events | Status: All',
    );
    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 1 of 3 events');
    await expect(screen.getByTestId(/^event-row-/)).toHaveCount(1);
    await expect(screen.getByTestId('event-row-evt-1001')).toContainText('order.created');
    await expect(screen.getByTestId('event-row-evt-1002')).toBeHidden();
    await expect(screen.getByTestId('event-row-evt-1003')).toBeHidden();
  });

  test('filters events by sidebar error status', async ({ screen }) => {
    await screen.getByRole('button', '422 / 500 Error').tap();

    await expect(screen.getByTestId('active-filter-status')).toHaveText(
      'Channel: All Channels | Status: 422 / 500 Error',
    );
    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 2 of 3 events');
    await expect(screen.getByTestId(/^event-row-/)).toHaveCount(2);
    await expect(screen.getByTestId('event-row-evt-1003')).toBeVisible();
    await expect(screen.getByTestId('event-row-evt-1002')).toBeVisible();
    await expect(screen.getByTestId('event-row-evt-1001')).toBeHidden();
  });

  test('filters events by search query matching payload content', async ({ screen }) => {
    await screen.getByRole('textbox', 'Search events').fill('card_declined');

    await expect(screen.getByTestId('event-count-summary')).toHaveText('Showing 1 of 3 events');
    await expect(screen.getByTestId(/^event-row-/)).toHaveCount(1);
    await expect(screen.getByTestId('detail-event-id')).toHaveText('evt-1002');
    await expect(screen.getByTestId('detail-event-type')).toHaveText('payment.failed');
    await expect(screen.getByTestId('event-row-evt-1001')).toBeHidden();
    await expect(screen.getByTestId('event-row-evt-1003')).toBeHidden();
  });

  test('updates simulation behavior across windows via Settings', async ({ desktop, screen }) => {
    const settingsWindow = await desktop.waitForWindow(() =>
      screen.getByRole('button', 'Settings…').tap(),
    );

    await screen.getByRole('radio', '100%').tap();
    await screen.getByRole('checkbox', 'Include Trace Metadata').check();
    await screen
      .getByTestId('settings-current-summary')
      .filter({ hasText: /Error Rate: 100% \| Trace: On/ })
      .waitFor();

    const mainWindow = await desktop.window({ title: 'Webhook & Event Inspector' });
    await mainWindow.activate();
    await settingsWindow.close();

    await screen.getByRole('button', 'Simulate Event').tap();

    expect(await settingsWindow.isClosed()).toBe(true);
    expect(await mainWindow.isActive()).toBe(true);
    await expect(screen.getByTestId('active-settings-badge')).toContainText(
      'Error Rate: 100% | Trace: On',
    );
    await expect(screen.getByTestId('detail-event-id')).toHaveText('evt-1004');
    await expect(screen.getByTestId('detail-event-status')).toHaveText('500 Error');
    await expect(screen.getByTestId('detail-event-type')).toHaveText('order.validation_failed');
    await expect(screen.getByTestId('detail-event-payload')).toContainText(
      '"traceId": "trc_evt-1004"',
    );
  });
});
