-- Seed (Phase 6): notification templates for the order, delivery, return, refund, seller account and product events
-- built in Phases 2-5. One row per (Code, Channel): 1 = SMS, 2 = Email, 3 = In-app. Audience: 1 = Buyer, 2 = Seller.
-- Insert-only: a template an admin has already edited is never overwritten when the script runs again.
-- SMS text must match the DLT-registered template before go-live; fill DltTemplateId from the admin screen.
-- {{name}} is the recipient's first name (or "there"); {{link}} is the page on the website.
MERGE [notifications].[NotificationTemplates] AS t
USING (VALUES
    -- ---------------------------------------------------------------- Orders (buyer)
    ('order.placed', 1, 1, 'orders', 1, N'Order placed (SMS)', NULL,
        N'VIENTO: Your order {{orderNumber}} ({{itemsText}}) is placed. {{paymentText}} Track it in My Orders.'),
    ('order.placed', 2, 1, 'orders', 1, N'Order placed (email)', N'Order {{orderNumber}} placed',
        N'Hello {{name}},

Thank you for shopping with VIENTO. Your order {{orderNumber}} has been placed.

{{itemsList}}

Total: {{total}}. {{paymentText}}
Delivering to: {{shipTo}}'),
    ('order.placed', 3, 1, 'orders', 1, N'Order placed (in-app)', N'Order {{orderNumber}} placed',
        N'{{itemsText}}, {{total}}. {{paymentText}}'),

    ('order.cancelled', 1, 1, 'orders', 1, N'Order cancelled (SMS)', NULL,
        N'VIENTO: {{itemsText}} in your order {{orderNumber}} {{verb}} been cancelled {{cancelledBy}}. {{refundText}}'),
    ('order.cancelled', 2, 1, 'orders', 1, N'Order cancelled (email)', N'Order {{orderNumber}} cancelled',
        N'Hello {{name}},

{{itemsText}} in your order {{orderNumber}} {{verb}} been cancelled {{cancelledBy}}. {{refundText}}'),
    ('order.cancelled', 3, 1, 'orders', 1, N'Order cancelled (in-app)', N'Order {{orderNumber}} cancelled',
        N'{{itemsText}} {{verb}} been cancelled {{cancelledBy}}. {{refundText}}'),

    ('order.shipped', 1, 1, 'orders', 0, N'Order shipped (SMS)', NULL,
        N'VIENTO: Your order {{subOrderNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('order.shipped', 2, 1, 'orders', 0, N'Order shipped (email)', N'Order {{subOrderNumber}} shipped',
        N'Hello {{name}},

Your order {{subOrderNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('order.shipped', 3, 1, 'orders', 0, N'Order shipped (in-app)', N'Order {{subOrderNumber}} shipped',
        N'On its way with {{courier}} (AWB {{awb}}).'),

    ('order.out_for_delivery', 1, 1, 'orders', 0, N'Out for delivery (SMS)', NULL,
        N'VIENTO: Your order {{subOrderNumber}} is out for delivery today. {{codText}}'),
    ('order.out_for_delivery', 2, 1, 'orders', 0, N'Out for delivery (email)', N'Order {{subOrderNumber}} out for delivery',
        N'Hello {{name}},

Your order {{subOrderNumber}} is out for delivery today. {{codText}}'),
    ('order.out_for_delivery', 3, 1, 'orders', 0, N'Out for delivery (in-app)', N'Out for delivery today',
        N'Order {{subOrderNumber}} arrives today. {{codText}}'),

    ('order.delivered', 1, 1, 'orders', 0, N'Delivered (SMS)', NULL,
        N'VIENTO: Your order {{subOrderNumber}} has been delivered. Thank you for shopping with VIENTO. {{returnText}}'),
    ('order.delivered', 2, 1, 'orders', 0, N'Delivered (email)', N'Order {{subOrderNumber}} delivered',
        N'Hello {{name}},

Your order {{subOrderNumber}} has been delivered. Thank you for shopping with VIENTO. {{returnText}}

Loved it? Rate and review your purchase from My Orders to help other shoppers.'),
    ('order.delivered', 3, 1, 'orders', 0, N'Delivered (in-app)', N'Order {{subOrderNumber}} delivered',
        N'Enjoy your purchase! Rate and review it from My Orders.'),

    ('order.delivery_failed', 1, 1, 'orders', 0, N'Delivery attempt failed (SMS)', NULL,
        N'VIENTO: The courier could not deliver your order {{subOrderNumber}} today. They will try again; please keep your phone reachable.'),
    ('order.delivery_failed', 2, 1, 'orders', 0, N'Delivery attempt failed (email)', N'Delivery attempt for {{subOrderNumber}}',
        N'Hello {{name}},

The courier could not deliver your order {{subOrderNumber}} today. They will try again; please keep your phone reachable.'),
    ('order.delivery_failed', 3, 1, 'orders', 0, N'Delivery attempt failed (in-app)', N'Delivery attempt failed',
        N'The courier could not deliver {{subOrderNumber}} today and will try again.'),

    ('order.rto', 1, 1, 'orders', 1, N'Not delivered, returned to seller (SMS)', NULL,
        N'VIENTO: We could not deliver your order {{subOrderNumber}}, so it is going back to the seller. {{refundText}}'),
    ('order.rto', 2, 1, 'orders', 1, N'Not delivered, returned to seller (email)', N'Order {{subOrderNumber}} could not be delivered',
        N'Hello {{name}},

We could not deliver your order {{subOrderNumber}}, so it is going back to the seller. {{refundText}}'),
    ('order.rto', 3, 1, 'orders', 1, N'Not delivered, returned to seller (in-app)', N'Order {{subOrderNumber}} not delivered',
        N'It is going back to the seller. {{refundText}}'),

    -- ---------------------------------------------------------------- Returns, exchanges and refunds (buyer)
    ('return.requested', 1, 1, 'returns', 0, N'Return requested (SMS)', NULL,
        N'VIENTO: We have received your {{requestType}} request {{returnNumber}}. The seller will review it within 48 hours.'),
    ('return.requested', 2, 1, 'returns', 0, N'Return requested (email)', N'Return {{returnNumber}} requested',
        N'Hello {{name}},

We have received your {{requestType}} request {{returnNumber}} for order {{orderNumber}}. The seller will review it within 48 hours.'),
    ('return.requested', 3, 1, 'returns', 0, N'Return requested (in-app)', N'Return {{returnNumber}} requested',
        N'The seller will review your {{requestType}} request within 48 hours.'),

    ('return.approved', 1, 1, 'returns', 0, N'Return approved (SMS)', NULL,
        N'VIENTO: Your {{requestType}} request {{returnNumber}} has been approved. {{pickupText}}'),
    ('return.approved', 2, 1, 'returns', 0, N'Return approved (email)', N'Return {{returnNumber}} approved',
        N'Hello {{name}},

Your {{requestType}} request {{returnNumber}} has been approved. {{pickupText}}'),
    ('return.approved', 3, 1, 'returns', 0, N'Return approved (in-app)', N'Return {{returnNumber}} approved',
        N'{{pickupText}}'),

    ('return.rejected', 1, 1, 'returns', 0, N'Return not approved (SMS)', NULL,
        N'VIENTO: Your return request {{returnNumber}} was not approved: {{reason}}. Contact VIENTO support if you need help.'),
    ('return.rejected', 2, 1, 'returns', 0, N'Return not approved (email)', N'Return {{returnNumber}} not approved',
        N'Hello {{name}},

Your return request {{returnNumber}} was not approved: {{reason}}.

If you need help, raise a ticket from the Help centre and our team will look into it.'),
    ('return.rejected', 3, 1, 'returns', 0, N'Return not approved (in-app)', N'Return {{returnNumber}} not approved',
        N'Reason: {{reason}}.'),

    ('return.picked_up', 1, 1, 'returns', 0, N'Return picked up (SMS)', NULL,
        N'VIENTO: The items of your return {{returnNumber}} have been picked up. We will update you once the seller receives them.'),
    ('return.picked_up', 2, 1, 'returns', 0, N'Return picked up (email)', N'Return {{returnNumber}} picked up',
        N'Hello {{name}},

The items of your return {{returnNumber}} have been picked up. We will update you once the seller receives them.'),
    ('return.picked_up', 3, 1, 'returns', 0, N'Return picked up (in-app)', N'Return {{returnNumber}} picked up',
        N'We will update you once the seller receives the items.'),

    ('return.update', 1, 1, 'returns', 0, N'Return update (SMS)', NULL,
        N'VIENTO: Update on your return {{returnNumber}}: {{update}}'),
    ('return.update', 3, 1, 'returns', 0, N'Return update (in-app)', N'Return {{returnNumber}} update',
        N'{{update}}'),

    ('return.refund_started', 1, 1, 'returns', 1, N'Return received, refund started (SMS)', NULL,
        N'VIENTO: The seller has received your return {{returnNumber}}. A refund of {{amount}} has been started {{refundHow}}.'),
    ('return.refund_started', 2, 1, 'returns', 1, N'Return received, refund started (email)', N'Return {{returnNumber}}: refund started',
        N'Hello {{name}},

The seller has received your return {{returnNumber}}. A refund of {{amount}} has been started {{refundHow}}.'),
    ('return.refund_started', 3, 1, 'returns', 1, N'Return received, refund started (in-app)', N'Refund of {{amount}} started',
        N'Return {{returnNumber}} received; the refund is on its way {{refundHow}}.'),

    ('exchange.received', 1, 1, 'returns', 0, N'Exchange items received (SMS)', NULL,
        N'VIENTO: The seller has received the items of your exchange {{returnNumber}}. Your replacement will be shipped soon.'),
    ('exchange.received', 3, 1, 'returns', 0, N'Exchange items received (in-app)', N'Exchange {{returnNumber}} received',
        N'Your replacement will be shipped soon.'),

    ('exchange.replacement_shipped', 1, 1, 'returns', 0, N'Replacement shipped (SMS)', NULL,
        N'VIENTO: Your replacement for {{returnNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('exchange.replacement_shipped', 2, 1, 'returns', 0, N'Replacement shipped (email)', N'Replacement for {{returnNumber}} shipped',
        N'Hello {{name}},

Your replacement for {{returnNumber}} has been shipped with {{courier}}, AWB {{awb}}. {{trackText}}'),
    ('exchange.replacement_shipped', 3, 1, 'returns', 0, N'Replacement shipped (in-app)', N'Replacement shipped',
        N'Your replacement for {{returnNumber}} is on its way with {{courier}} (AWB {{awb}}).'),

    ('exchange.completed', 1, 1, 'returns', 0, N'Exchange completed (SMS)', NULL,
        N'VIENTO: Your replacement for {{returnNumber}} has been delivered. Thank you for shopping with VIENTO.'),
    ('exchange.completed', 3, 1, 'returns', 0, N'Exchange completed (in-app)', N'Exchange {{returnNumber}} completed',
        N'Your replacement has been delivered.'),

    ('refund.processed', 1, 1, 'returns', 1, N'Refund processed (SMS)', NULL,
        N'VIENTO: Your refund {{refundNumber}} of {{amount}}{{forOrder}} has been processed. {{whereText}}'),
    ('refund.processed', 2, 1, 'returns', 1, N'Refund processed (email)', N'Refund {{refundNumber}} processed',
        N'Hello {{name}},

Your refund {{refundNumber}} of {{amount}}{{forOrder}} has been processed. {{whereText}}'),
    ('refund.processed', 3, 1, 'returns', 1, N'Refund processed (in-app)', N'Refund of {{amount}} processed',
        N'Refund {{refundNumber}}{{forOrder}}. {{whereText}}'),

    -- ---------------------------------------------------------------- Orders and returns (seller)
    ('seller.order.new', 1, 2, 'orders', 1, N'New order for seller (SMS)', NULL,
        N'VIENTO Seller: New order {{subOrderNumber}} - {{itemsText}}, {{total}} {{codText}}. Please accept it in your seller panel.'),
    ('seller.order.new', 2, 2, 'orders', 1, N'New order for seller (email)', N'New order {{subOrderNumber}}',
        N'You have a new order for {{storeName}}.

{{itemsList}}

Order value: {{total}} {{codText}}.

Please accept and pack it from your seller panel.'),
    ('seller.order.new', 3, 2, 'orders', 1, N'New order for seller (in-app)', N'New order {{subOrderNumber}}',
        N'{{itemsText}}, {{total}} {{codText}}. Accept it to start packing.'),

    ('seller.order.cancelled', 1, 2, 'orders', 1, N'Order lines cancelled, seller (SMS)', NULL,
        N'VIENTO Seller: {{subOrderNumber}} - cancelled ({{items}}). Do not ship these items.'),
    ('seller.order.cancelled', 2, 2, 'orders', 1, N'Order lines cancelled, seller (email)', N'Order {{subOrderNumber}} cancelled',
        N'These items of order {{subOrderNumber}} were cancelled and must not be shipped: {{items}}.'),
    ('seller.order.cancelled', 3, 2, 'orders', 1, N'Order lines cancelled, seller (in-app)', N'Order {{subOrderNumber}} cancelled',
        N'Do not ship: {{items}}.'),

    ('seller.return.requested', 1, 2, 'returns', 1, N'Return request, seller (SMS)', NULL,
        N'VIENTO Seller: {{requestType}} request {{returnNumber}} for {{subOrderNumber}}. Please approve or reject it in your seller panel.'),
    ('seller.return.requested', 2, 2, 'returns', 1, N'Return request, seller (email)', N'Return request {{returnNumber}}',
        N'The buyer has asked to {{requestType}} items of order {{subOrderNumber}} (reason: {{reason}}). Please review it in your seller panel.'),
    ('seller.return.requested', 3, 2, 'returns', 1, N'Return request, seller (in-app)', N'Return request {{returnNumber}}',
        N'Order {{subOrderNumber}}, reason: {{reason}}. Approve or reject it.'),

    -- ---------------------------------------------------------------- Seller account and products
    ('seller.account.submitted', 1, 2, 'account', 1, N'Seller application received (SMS)', NULL,
        N'VIENTO: We received the seller application for {{storeName}}. Our team usually reviews it within 2 working days.'),
    ('seller.account.submitted', 2, 2, 'account', 1, N'Seller application received (email)', N'We received your seller application',
        N'Hello {{name}},

We received the seller application for {{storeName}}. Our team usually reviews it within 2 working days.

Seller ID: {{sellerCode}}'),
    ('seller.account.submitted', 3, 2, 'account', 1, N'Seller application received (in-app)', N'Application received',
        N'We usually review applications within 2 working days.'),

    ('seller.account.under_review', 1, 2, 'account', 1, N'Seller application under review (SMS)', NULL,
        N'VIENTO: Your seller application for {{storeName}} is now being reviewed.'),
    ('seller.account.under_review', 2, 2, 'account', 1, N'Seller application under review (email)', N'Your seller application is under review',
        N'Hello {{name}},

Your seller application for {{storeName}} is now being reviewed.

Seller ID: {{sellerCode}}'),
    ('seller.account.under_review', 3, 2, 'account', 1, N'Seller application under review (in-app)', N'Application under review',
        N'Our team is reviewing your application for {{storeName}}.'),

    ('seller.account.action_required', 1, 2, 'account', 1, N'Seller application needs changes (SMS)', NULL,
        N'VIENTO: Your seller application for {{storeName}} needs changes: {{reason}}. Please sign in to update it.'),
    ('seller.account.action_required', 2, 2, 'account', 1, N'Seller application needs changes (email)', N'Action needed on your seller application',
        N'Hello {{name}},

Your seller application for {{storeName}} needs changes: {{reason}}. Please sign in to update it.

Seller ID: {{sellerCode}}'),
    ('seller.account.action_required', 3, 2, 'account', 1, N'Seller application needs changes (in-app)', N'Action needed on your application',
        N'{{reason}}.'),

    ('seller.account.approved', 1, 2, 'account', 1, N'Seller approved (SMS)', NULL,
        N'VIENTO: Congratulations! {{storeName}} is approved. You can now start listing products on VIENTO.'),
    ('seller.account.approved', 2, 2, 'account', 1, N'Seller approved (email)', N'Your seller account is approved',
        N'Hello {{name}},

Congratulations! {{storeName}} is approved. You can now start listing products on VIENTO.

Seller ID: {{sellerCode}}'),
    ('seller.account.approved', 3, 2, 'account', 1, N'Seller approved (in-app)', N'Your store is approved',
        N'You can now start listing products on VIENTO.'),

    ('seller.account.reinstated', 1, 2, 'account', 1, N'Seller reinstated (SMS)', NULL,
        N'VIENTO: {{storeName}} has been reinstated. You can sell on VIENTO again.'),
    ('seller.account.reinstated', 2, 2, 'account', 1, N'Seller reinstated (email)', N'Your seller account is active again',
        N'Hello {{name}},

{{storeName}} has been reinstated. You can sell on VIENTO again.

Seller ID: {{sellerCode}}'),
    ('seller.account.reinstated', 3, 2, 'account', 1, N'Seller reinstated (in-app)', N'Your store is active again',
        N'You can sell on VIENTO again.'),

    ('seller.account.rejected', 1, 2, 'account', 1, N'Seller rejected (SMS)', NULL,
        N'VIENTO: We could not approve the seller application for {{storeName}}. Reason: {{reason}}.'),
    ('seller.account.rejected', 2, 2, 'account', 1, N'Seller rejected (email)', N'Update on your seller application',
        N'Hello {{name}},

We could not approve the seller application for {{storeName}}. Reason: {{reason}}.

Seller ID: {{sellerCode}}'),
    ('seller.account.rejected', 3, 2, 'account', 1, N'Seller rejected (in-app)', N'Application not approved',
        N'Reason: {{reason}}.'),

    ('seller.account.suspended', 1, 2, 'account', 1, N'Seller suspended (SMS)', NULL,
        N'VIENTO: {{storeName}} has been suspended. Reason: {{reason}}. Contact seller support for help.'),
    ('seller.account.suspended', 2, 2, 'account', 1, N'Seller suspended (email)', N'Your seller account is suspended',
        N'Hello {{name}},

{{storeName}} has been suspended. Reason: {{reason}}. Contact seller support for help.

Seller ID: {{sellerCode}}'),
    ('seller.account.suspended', 3, 2, 'account', 1, N'Seller suspended (in-app)', N'Your store is suspended',
        N'Reason: {{reason}}. Raise a ticket from Help if you need support.'),

    ('seller.product.approved', 1, 2, 'account', 0, N'Product approved (SMS)', NULL,
        N'VIENTO: Your product "{{productName}}" ({{productCode}}) {{statusText}}.'),
    ('seller.product.approved', 3, 2, 'account', 0, N'Product approved (in-app)', N'Product {{productCode}} is live',
        N'"{{productName}}" {{statusText}}.'),

    ('seller.product.rejected', 1, 2, 'account', 0, N'Product not approved (SMS)', NULL,
        N'VIENTO: Your product "{{productName}}" ({{productCode}}) was not approved. Reason: {{reason}}. Edit it and send it again.'),
    ('seller.product.rejected', 3, 2, 'account', 0, N'Product not approved (in-app)', N'Product {{productCode}} not approved',
        N'Reason: {{reason}}. Edit it and send it again.'),

    ('seller.product.disabled', 1, 2, 'account', 0, N'Product taken off (SMS)', NULL,
        N'VIENTO: Your product "{{productName}}" ({{productCode}}) was taken off VIENTO. Reason: {{reason}}.'),
    ('seller.product.disabled', 3, 2, 'account', 0, N'Product taken off (in-app)', N'Product {{productCode}} taken off',
        N'Reason: {{reason}}.')
) AS s ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body])
ON t.[Code] = s.[Code] AND t.[Channel] = s.[Channel]
WHEN NOT MATCHED THEN
    INSERT ([Code], [Channel], [Audience], [Category], [IsTransactional], [Name], [Subject], [Body])
    VALUES (s.[Code], s.[Channel], s.[Audience], s.[Category], s.[IsTransactional], s.[Name], s.[Subject], s.[Body]);
GO
