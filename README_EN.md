# Olist Sales and Delivery Dashboard (Power BI, Tableau)

[Українська версія](README.md)

A two-page dashboard on data from Olist, a Brazilian marketplace, covering January 2017 to August 2018. It uses the same data as my [SQL project](https://github.com/ShatunovaKateryna/olist-sql-audit), built into a model and laid out for a manager to explore, not only an analyst.

Tools: PostgreSQL, Power BI (Power Query, DAX), Tableau Public.

Tableau Public dashboard: [Olist E-commerce Dashboard](https://public.tableau.com/app/profile/kateryna.shatunova/viz/OlistE-commerceDashboard_17963924901930/Sales)

## What the dashboard shows

The Sales Overview page answers how and where the store makes money.

![Sales Overview](images/page1.png)

Monthly revenue grew from 112K BRL in January 2017 to 925K in January 2018 and then stopped growing. January–August 2018 brought 141% more revenue than the same months of 2017, yet month by month 2018 stays flat. The biggest jump is November 2017 (Black Friday). Three states (São Paulo, Rio de Janeiro, Minas Gerais) bring 63% of revenue.

The Customers & Delivery page explains why customers do not come back.

![Customers & Delivery](images/page2.png)

Only 3% of customers buy again. The average review score is 4.29 when a parcel arrives on time and 1.70 when it is more than a week late, and in that case 79% of reviews give 1 or 2 stars. The scatter chart shows that a broken promise about the date is what hurts the score. In Amazonas delivery takes 26 days on average, yet only 2.8% of orders are late, while in Alagoas delivery takes 24 days and 21% of orders are late.

## Data model

![Model](images/model.png)

The data is prepared in PostgreSQL. The script [`sql/bi_views.sql`](sql/bi_views.sql) creates views that Power BI connects to directly:

- `Sales`: order items (revenue, product, seller).
- `Orders`: orders (delivery days, delay, review score).
- Dimensions `Customer`, `Product`, `Seller`, plus a calendar built in DAX.

There are two fact tables because revenue is counted per item, while delivery and reviews belong to the whole order. In a single table an order with three items would count its review three times. Both facts share the `Customer` and `Calendar` dimensions.

Only delivered orders are included. Revenue is the sum of `price` without shipping. A customer is identified by `customer_unique_id`, since Olist creates a new `customer_id` for every order.

## DAX measures

| Measure | What it calculates |
|---|---|
| Revenue, Orders, Customers, Avg Order Value | core sales metrics |
| Revenue YoY % | change vs. the same period a year earlier, for the latest year in the filter |
| Revenue MoM % | change vs. the previous month, starting from February 2017 |
| Repeat Customers, Repeat Rate % | customers with two or more orders |
| Avg Delivery Days, Late %, Avg Review Score, Low Score % | delivery and reviews |

I checked every measure against the results of my SQL queries, and twice that caught a bug. `Low Score %` first showed 13.4% instead of 12.8%: in DAX a blank value counts as zero in a `<= 2` comparison, so 646 orders without a review were counted as bad ones. MoM for January 2017 showed growth in the hundreds of thousands of percent, because it compared the month with December 2016, which has a single order in the data.

## Files

- `olist-bi-dashboard.pbix`: the Power BI report.
- `sql/bi_views.sql`: BI views in PostgreSQL.
- `images/`: screenshots of the pages and the model.

## How to reproduce

1. Build the database following [olist-sql-audit](https://github.com/ShatunovaKateryna/olist-sql-audit).
2. Run `sql/bi_views.sql` in the `ecommerce` database.
3. Open `olist-bi-dashboard.pbix` and point Transform data → Data source settings to your PostgreSQL server.
