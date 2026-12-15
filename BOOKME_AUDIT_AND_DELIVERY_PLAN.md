# BookMe audit and delivery plan

| Prior behavior | Current behavior |
| --- | --- |
| Sample accounts, a fixed phone code and simulated password reset | Firebase email/password registration and sign-in, persistent sessions, real reset links and email verification. |
| Hard-coded admin and host assumptions | Separate Admin sign in and dashboard for provisioned, verified Firebase accounts. Property hosts submit listings for admin review. |
| Static Home cards, saved stays and profile | Home lists published properties. Search, price and category filters use those records. Bookmarks and profile updates persist per account. |
| Checkout displayed payment success without checking inventory or charging | Server transactions hold each night, enforce the room capacity and calculate the price. Checkout reserves the room and records payment due at the property. |
| Trips displayed examples and actions showed messages | Trips show saved reservations. Customers can change or cancel eligible reservations. The property can check in guests, record an actual payment received and complete the stay. |
| Profiles claimed instant student verification | Staff review institutional details. The approved status controls the server-side student rate. |
| Static reviews and notifications | Completed stays can receive one review per reservation. In-app notifications record booking, listing and verification events. |
| Client writes could update privileged fields | Rules protect profiles, bookings and listings. Privileged changes run through authenticated Firebase functions. |

## Live launch plan

1. **Connect the live backend.** Create and register the Firebase project,
   enable the live sign-in provider, deploy Firestore rules and Cloud Functions,
   and provision named staff accounts. Maintain separate Firebase projects for
   testing and live customer data.
2. **Prepare inventory.** Submit actual properties, verify their owner and room
   capacity, then publish them in the admin dashboard. Use policy and contact
   information agreed with each property. Photo links need to be publicly
   accessible over HTTPS.
3. **Validate release behavior.** Run the emulator integration checks, then test
   signup, password reset, property booking, a full stay, payment received,
   cancellation and staff access on the configured live Android and web builds.
   Use the organization's release signing key for public APK distribution.
4. **Add online payments if required.** Choose a merchant provider, use its
   hosted or SDK checkout, and reconcile payment status and refunds using
   verified provider webhooks before showing online payment options.

Production configuration, live inventory, live email delivery, public
distribution and a payment merchant account are external launch dependencies.
SMS verification and push notifications require separate service setup.
